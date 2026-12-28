#!/bin/bash
# Packs a built app into a disk image: tools/dmg/make.sh <刷百遍.app> <out.dmg>
# Needs dmgbuild (pip install dmgbuild); set PYTHON to the Python that has it.
set -euo pipefail
app=$1 out=$2 here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
swiftc "$here/background.swift" -o "$tmp/bg"
"$tmp/bg" "$tmp/1.png" 1; "$tmp/bg" "$tmp/2.png" 2
tiffutil -cathidpicheck "$tmp/1.png" "$tmp/2.png" -out "$tmp/bg.tiff" 2>/dev/null
rm -f "$out"
"${PYTHON:-python3}" -m dmgbuild -s "$here/settings.py" -D app="$app" -D background="$tmp/bg.tiff" "刷百遍" "$out"
