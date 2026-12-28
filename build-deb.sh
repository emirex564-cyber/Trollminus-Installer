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

ar -cr "$out" "$tmp/debian-binary" "$tmp/control.tar.gz" "$tmp/data.tar.gz"
