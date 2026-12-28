#!/bin/sh
set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
SDK="${SDKROOT:-$(xcrun --sdk iphoneos --show-sdk-path)}"
OUT="$ROOT/Application/build-no-xcode"
APP="$OUT/TrollminusInstaller.app"
OBJ="$OUT/obj"

CC="${CC:-clang}"
LDID="${LDID:-ldid}"
MIN_IOS="${MIN_IOS:-15.0}"
ARCH="${ARCH:-arm64}"

mkdir -p "$ROOT/BuildSupport"
ln -sfn "$ROOT/Application/Frameworks/Preferences.framework/Headers" "$ROOT/BuildSupport/Preferences"
ln -sfn "$ROOT/Application/Dopamine/App Delegates" "$ROOT/BuildSupport/AppDelegates"

INCLUDES="-I$ROOT/BuildSupport -I$ROOT/BuildSupport/AppDelegates -I$ROOT/BaseBin/.include -I$ROOT/Application/Frameworks -I$ROOT/Application/Frameworks/Preferences.framework/Headers"
for d in "$ROOT/Application/Dopamine" "$ROOT/Application/Dopamine/Exploits" "$ROOT/Application/Dopamine/Exploits/Terminus/krw" "$ROOT/Application/Dopamine/Exploits/Terminus/kaslr" "$ROOT/Application/Dopamine/Exploits/Terminus/third_party/libgrabkernel2/include" "$ROOT/Application/Dopamine/Exploits/Terminus/third_party/partial/include"; do
    INCLUDES="$INCLUDES -I$d"
done
for d in $(find "$ROOT/Application/Dopamine" -type d | grep -v 'App Delegates'); do
    INCLUDES="$INCLUDES -I$d"
done

CFLAGS="-isysroot $SDK -arch $ARCH -miphoneos-version-min=$MIN_IOS -fobjc-arc -fblocks -fmodules -O2 -Wno-deprecated-declarations -DCPUFAMILY_ARM_COLL=0x12345678 -DCPUFAMILY_ARM_TAHITI=0x12345679 $INCLUDES"

for required in \
    "$ROOT/bootstrap_1800.tar.zst" \
    "$ROOT/bootstrap_1900.tar.zst" \
    "$ROOT/BaseBin/basebin.tar" \
    "$ROOT/BaseBin/basebin.tc"; do
    if [ ! -f "$required" ]; then
        echo "missing required jailbreak resource: $required" >&2
        exit 1
    fi
done

rm -rf "$OUT"
mkdir -p "$OBJ" "$APP/Frameworks"

compile_one() {
    src="$1"
    tag="$2"
    ext="${src##*.}"
    obj="$OBJ/$tag.o"
    case "$ext" in
        m) "$CC" $CFLAGS -x objective-c -c "$src" -o "$obj" ;;
        c) "$CC" $CFLAGS -x c -c "$src" -o "$obj" ;;
        s) "$CC" -isysroot "$SDK" -arch "$ARCH" -miphoneos-version-min="$MIN_IOS" $INCLUDES -c "$src" -o "$obj" ;;
        *) echo "unsupported source: $src" >&2; exit 2 ;;
    esac
    printf '%s\n' "$obj"
}

build_framework() {
    name="$1"
    info="$2"
    shift 2
    framework="$OUT/$name.framework"
    mkdir -p "$framework/Headers" "$framework/Resources"
    objects=""
    index=0
    for src in "$@"; do
        objects="$objects $(compile_one "$src" "$name-$index")"
        index=$((index + 1))
    done
    if [ -z "$objects" ]; then
        "$CC" -isysroot "$SDK" -arch "$ARCH" -miphoneos-version-min="$MIN_IOS" -x c -c /dev/null -o "$OBJ/$name-empty.o"
        objects="$OBJ/$name-empty.o"
    fi
    "$CC" -isysroot "$SDK" -arch "$ARCH" -miphoneos-version-min="$MIN_IOS" -dynamiclib -undefined dynamic_lookup -install_name "@rpath/$name.framework/$name" -o "$framework/$name" $objects
    /usr/bin/plutil -convert binary1 -o "$framework/Info.plist" "$info"
}

build_framework kfd "$ROOT/Application/Dopamine/Exploits/kfd/Info.plist" \
    "$ROOT/Application/Dopamine/Exploits/kfd/kfd.m"
build_framework dmaFail "$ROOT/Application/Dopamine/Exploits/dmaFail/Info.plist" \
    "$ROOT/Application/Dopamine/Exploits/dmaFail/dmaFail.c"
build_framework badRecovery "$ROOT/Application/Dopamine/Exploits/badRecovery/Info.plist" \
    "$ROOT/Application/Dopamine/Exploits/badRecovery/badRecovery.s" \
    "$ROOT/Application/Dopamine/Exploits/badRecovery/badRecovery.m"
build_framework weightBufs "$ROOT/Application/Dopamine/Exploits/weightBufs/Info.plist" \
    "$ROOT/Application/Dopamine/Exploits/weightBufs/exploit/ANEDirectIn.c" \
    "$ROOT/Application/Dopamine/Exploits/weightBufs/weightBufs.m" \
    "$ROOT/Application/Dopamine/Exploits/weightBufs/exploit/exploit.m" \
    "$ROOT/Application/Dopamine/Exploits/weightBufs/exploit/utils.c" \
    "$ROOT/Application/Dopamine/Exploits/weightBufs/exploit/IOGPU.c" \
    "$ROOT/Application/Dopamine/Exploits/weightBufs/exploit/IOSurface.c"
build_framework multicast_bytecopy "$ROOT/Application/Dopamine/Exploits/multicast_bytecopy/Info.plist" \
    "$ROOT/Application/Dopamine/Exploits/multicast_bytecopy/exploit/IOGPU.c" \
    "$ROOT/Application/Dopamine/Exploits/multicast_bytecopy/exploit/spray.c" \
    "$ROOT/Application/Dopamine/Exploits/multicast_bytecopy/multicast_bytecopy.m" \
    "$ROOT/Application/Dopamine/Exploits/multicast_bytecopy/exploit/exploit.c" \
    "$ROOT/Application/Dopamine/Exploits/multicast_bytecopy/exploit/kernel_base.c" \
    "$ROOT/Application/Dopamine/Exploits/multicast_bytecopy/exploit/necp.c" \
    "$ROOT/Application/Dopamine/Exploits/multicast_bytecopy/exploit/port_utils.c" \
    "$ROOT/Application/Dopamine/Exploits/multicast_bytecopy/exploit/kernel_rw.c" \
    "$ROOT/Application/Dopamine/Exploits/multicast_bytecopy/exploit/mcast.c" \
    "$ROOT/Application/Dopamine/Exploits/multicast_bytecopy/exploit/IOSurfaceRoot.c"
build_framework DarkSword "$ROOT/Application/Dopamine/Exploits/DarkSword/Info.plist" \
    "$ROOT/Application/Dopamine/Exploits/DarkSword/DarkSword.m"
build_framework ClearSword "$ROOT/Application/Dopamine/Exploits/ClearSword/Info.plist"
build_framework momentarius "$ROOT/Application/Dopamine/Exploits/momentarius/Info.plist" \
    "$ROOT/Application/Dopamine/Exploits/momentarius/utils.c" \
    "$ROOT/Application/Dopamine/Exploits/momentarius/momentarius_a12.c" \
    "$ROOT/Application/Dopamine/Exploits/momentarius/momentarius_a13.c" \
    "$ROOT/Application/Dopamine/Exploits/momentarius/momentarius.c"
build_framework Titan "$ROOT/Application/Dopamine/Exploits/Titan/Info.plist" \
    "$ROOT/Application/Dopamine/Exploits/Titan/exploit/ipc_port.c" \
    "$ROOT/Application/Dopamine/Exploits/Titan/exploit/IOGPUDevice.c" \
    "$ROOT/Application/Dopamine/Exploits/Titan/Titan.m" \
    "$ROOT/Application/Dopamine/Exploits/Titan/exploit/gfx.m" \
    "$ROOT/Application/Dopamine/Exploits/Titan/exploit/gfx_patchfinder.c" \
    "$ROOT/Application/Dopamine/Exploits/Titan/exploit/info.c" \
    "$ROOT/Application/Dopamine/Exploits/Titan/exploit/titan.m" \
    "$ROOT/Application/Dopamine/Exploits/Titan/exploit/kernel_patchfinder.c"
build_framework Terminus "$ROOT/Application/Dopamine/Exploits/Terminus/Info.plist" \
    "$ROOT/Application/Dopamine/Exploits/Terminus/Terminus.m" \
    "$ROOT/Application/Dopamine/Exploits/Terminus/krw/krw.m" \
    "$ROOT/Application/Dopamine/Exploits/Terminus/krw/krw_api.m" \
    "$ROOT/Application/Dopamine/Exploits/Terminus/krw/hwx_layout.m" \
    "$ROOT/Application/Dopamine/Exploits/Terminus/krw/target_profile.m" \
    "$ROOT/Application/Dopamine/Exploits/Terminus/krw/transport.m" \
    "$ROOT/Application/Dopamine/Exploits/Terminus/krw/libkrw_conformance.m" \
    "$ROOT/Application/Dopamine/Exploits/Terminus/kaslr/kaslr_slide.c" \
    "$ROOT/Application/Dopamine/Exploits/Terminus/kaslr/leak.c" \
    "$ROOT/Application/Dopamine/Exploits/Terminus/third_party/libgrabkernel2/src/appledb.m" \
    "$ROOT/Application/Dopamine/Exploits/Terminus/third_party/libgrabkernel2/src/grabkernel.m" \
    "$ROOT/Application/Dopamine/Exploits/Terminus/third_party/libgrabkernel2/src/utils.m" \
    "$ROOT/Application/Dopamine/Exploits/Terminus/third_party/partial/src/partial.m"

framework="$APP/Frameworks"
for name in kfd dmaFail badRecovery weightBufs multicast_bytecopy DarkSword ClearSword momentarius Titan Terminus; do
    cp -R "$OUT/$name.framework" "$framework/"
done
for name in libchoma libjailbreak libxpf; do
    cp "$ROOT/BaseBin/.build/$name.dylib" "$framework/$name.dylib"
done

APP_OBJECTS=""
index=0
for dir in "$ROOT/Application/Dopamine/Extensions" "$ROOT/Application/Dopamine/UI" "$ROOT/Application/Dopamine/Jailbreak" "$ROOT/Application/Dopamine/App Delegates"; do
    while IFS= read -r src; do
        APP_OBJECTS="$APP_OBJECTS $(compile_one "$src" "app-$index")"
        index=$((index + 1))
    done <<EOF
$(find "$dir" -type f \( -name '*.m' -o -name '*.c' \) -print | sort)
EOF
done
APP_OBJECTS="$APP_OBJECTS $(compile_one "$ROOT/Application/Dopamine/main.m" "app-$index")"
index=$((index + 1))
APP_OBJECTS="$APP_OBJECTS $(compile_one "$ROOT/Application/Dopamine/Exploits/momentarius/momentarius.c" "app-$index")"

"$CC" -isysroot "$SDK" -arch "$ARCH" -miphoneos-version-min="$MIN_IOS" -fobjc-arc -fmodules -o "$APP/TrollminusInstaller" $APP_OBJECTS \
    -F"$ROOT/Application/Frameworks" -F"$OUT" \
    -L"$ROOT/BaseBin/.build" -L"$ROOT/Application/Dopamine/Dependencies" -L"$ROOT/BaseBin/dopamine/external/lib" \
    -ljailbreak -lxpf -lchoma -lgrabkernel2 -lzstd -lMobileGestalt -lz -framework UIKit -framework Foundation \
    -framework CoreGraphics -framework CoreServices -framework IOKit -framework LocalAuthentication \
    -framework Security -framework UniformTypeIdentifiers -framework QuartzCore -framework Preferences \
    -framework Terminus -framework momentarius -framework Titan -framework DarkSword -framework ClearSword \
    -framework multicast_bytecopy -framework weightBufs -framework kfd -framework dmaFail -framework badRecovery \
    -Wl,-rpath,@executable_path/Frameworks

cp "$ROOT/Application/Dopamine/Info.plist" "$APP/Info.plist"
mkdir -p "$APP/Resources"
find "$ROOT/Application/Dopamine/Resources" -maxdepth 1 -type f ! -name '.gitignore' -exec cp {} "$APP/Resources/" \;
cp "$ROOT/BaseBin/basebin.tar" "$APP/Resources/basebin.tar"
cp "$ROOT/BaseBin/basebin.tc" "$APP/Resources/basebin.tc"
# These files are referenced by the Xcode target as project resources even
# though they live outside Application/Dopamine/Resources in the repository.
# Keep them in the IPA or DOBootstrapper cannot create /var/jb.
for resource in \
    "$ROOT/bootstrap_1800.tar.zst" \
    "$ROOT/bootstrap_1900.tar.zst" \
    "$ROOT/Packages/additional/launchctl_1_1.2.0_iphoneos-arm64.deb" \
    "$ROOT/Packages/libkrw-provider/libkrw-dopamine.deb" \
    "$ROOT/Packages/libroot/libroot.deb" \
    "$ROOT/Packages/basebin-link/basebin-link.deb" \
    "$ROOT/Application/Dopamine/UI/PkgManagers/PkgManagers.plist" \
    "$ROOT/Application/Dopamine/UI/Themes/Themes.plist" \
    "$ROOT/Application/Dopamine/UI/Settings/Credits.plist"; do
    if [ -f "$resource" ]; then
        cp "$resource" "$APP/Resources/"
    fi
done
for localization in "$ROOT"/Application/Dopamine/*.lproj; do
    if [ -d "$localization" ]; then
        cp -R "$localization" "$APP/"
    fi
done
rm -f "$APP/Resources/sileo.deb" "$APP/Resources/zebra.deb" "$APP/Resources/sileo-persona-fixed.bin.zst" "$APP/Resources/giveMeRoot-sileo-fixed.bin.zst" "$APP/Resources/LICENSE_Sileo.md" "$APP/Resources/LICENSE_Zebra.md"
cp "$ROOT/Application/Dopamine/Dopamine.entitlements" "$OUT/Trollminus.entitlements"

for name in libchoma libjailbreak libxpf; do
    install_name_tool -change "@loader_path/$name.dylib" "@rpath/$name.dylib" "$APP/TrollminusInstaller"
done

"$LDID" -S"$ROOT/Application/Dopamine/Dopamine.entitlements" "$APP/TrollminusInstaller"
for binary in "$APP"/Frameworks/*.framework/* "$APP"/Frameworks/*.dylib; do
    if [ -f "$binary" ]; then
        case "$binary" in
            */Info.plist) ;;
            *) "$LDID" -S "$binary" ;;
        esac
    fi
done

mkdir -p "$ROOT/Application"
(cd "$OUT" && rm -rf Payload Trollminus-Installer.ipa && mkdir Payload && cp -R TrollminusInstaller.app Payload/ && zip -qry Trollminus-Installer.ipa Payload)
cp "$OUT/Trollminus-Installer.ipa" "$ROOT/Application/Trollminus-Installer.ipa"
printf '%s\n' "$ROOT/Application/Trollminus-Installer.ipa"
