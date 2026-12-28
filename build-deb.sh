#!/bin/sh
set -eu

out="$1"
root="$2"
control="$3"

tmp="$(mktemp -d "${TMPDIR:-/tmp}/trollminus-deb.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

printf '2.0\n' > "$tmp/debian-binary"
bsdtar -C "$root/DEBIAN" -czf "$tmp/control.tar.gz" "$control"
bsdtar -C "$root" -czf "$tmp/data.tar.gz" --exclude='./DEBIAN' .

# Darwin ar otherwise adds a ranlib symbol-table member. Debian packages are
# a three-member archive and dpkg rejects that extra member.
# Darwin ar always regenerates a Mach-O symbol table, which turns a Debian
# archive into an invalid package. Write the small ar container directly.
printf '!<arch>\n' > "$out"
write_member() {
    member="$1"
    name="$2"
    size="$(stat -f%z "$member")"
    printf '%-16s%-12s%-6s%-6s%-8s%-10s`\n' \
        "$name" "$(date +%s)" 0 0 100644 "$size" >> "$out"
    cat "$member" >> "$out"
    if [ $((size % 2)) -ne 0 ]; then
        printf '\n' >> "$out"
    fi
}
write_member "$tmp/debian-binary" debian-binary
write_member "$tmp/control.tar.gz" control.tar.gz
write_member "$tmp/data.tar.gz" data.tar.gz
