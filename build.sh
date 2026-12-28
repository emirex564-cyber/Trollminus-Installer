#!/bin/bash
set -euo pipefail

ROOT="$(pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

if [ -z "${THEOS:-}" ]; then
    git clone --depth 1 https://github.com/theos/theos "$WORK/theos"
    export THEOS="$WORK/theos"
fi

git clone --depth 1 --recurse-submodules https://github.com/EliasGabr/Dopamine-iPhone11 "$WORK/source"
cp "$ROOT/Overlay/DOPkgManagerPickerViewController.m" "$WORK/source/Application/Dopamine/UI/PkgManagers/DOPkgManagerPickerViewController.m"

python3 - "$WORK/source" <<'PY'
from pathlib import Path
import plistlib
import sys

root = Path(sys.argv[1])

info = root / "Application/Dopamine/Info.plist"
data = plistlib.loads(info.read_bytes())
data["CFBundleIdentifier"] = "com.emirex564.trollminus-installer"
data["CFBundleExecutable"] = "TrollminusInstaller"
data["CFBundlePackageType"] = "APPL"
data["CFBundleShortVersionString"] = "1.0"
data["CFBundleVersion"] = "1"
data["CFBundleSupportedPlatforms"] = ["iPhoneOS"]
data["LSRequiresIPhoneOS"] = True
data["MinimumOSVersion"] = "15.0"
data["UIDeviceFamily"] = [1, 2]
data["CFBundleDisplayName"] = "Trollminus Installer"
data["CFBundleName"] = "Trollminus Installer"
info.write_bytes(plistlib.dumps(data, fmt=plistlib.FMT_XML))

pkg = root / "Application/Dopamine/UI/PkgManagers/PkgManagers.plist"
pkg.write_text("""<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><array/></plist>
""")

bootstrap = root / "Application/Dopamine/Jailbreak/DOBootstrapper.m"
text = bootstrap.read_text()
text = text.replace("""NSError *error = [self installPackageManagers];
        if (error) return error;""", "// Trollminus does not install Sileo or Zebra.")
text = text.replace("""    NSError *helperError = [self repairSileoRootHelper];
    if (helperError) return helperError;
    NSError *sileoError = [self repairSileoExecutable];
    if (sileoError) return sileoError;
""", "")
bootstrap.write_text(text)

for name in ("sileo.deb", "zebra.deb", "sileo-persona-fixed.bin.zst", "giveMeRoot-sileo-fixed.bin.zst", "LICENSE_Sileo.md", "LICENSE_Zebra.md"):
    path = root / "Application/Dopamine/Resources" / name
    if path.exists():
        path.unlink()

makefile = root / "Application/Makefile"
text = makefile.read_text()
text = text.replace("all: Dopamine.ipa", "all: Trollminus-Installer.ipa")
text = text.replace("Dopamine.ipa:", "Trollminus-Installer.ipa:")
text = text.replace("rm -rf Payload Dopamine.ipa", "rm -rf Payload Trollminus-Installer.ipa")
text = text.replace("zip -Ar Dopamine.ipa Payload", "zip -Ar Trollminus-Installer.ipa Payload")
text = text.replace("cp Dopamine.ipa Dopamine.tipa", "cp Trollminus-Installer.ipa Trollminus-Installer.tipa")
text = text.replace("rm -rf build Payload Dopamine.ipa Dopamine.tipa", "rm -rf build Payload Trollminus-Installer.ipa Trollminus-Installer.tipa")
makefile.write_text(text)
PY

cd "$WORK/source"
./Application/Dopamine/Resources/download_bootstraps.sh
make NIGHTLY=1
mkdir -p "$ROOT/Application"
cp Application/Trollminus-Installer.ipa "$ROOT/Application/Trollminus-Installer.ipa"
