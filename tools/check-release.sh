#!/bin/bash
# Checks that every place naming the version agrees.
#   tools/check-release.sh            before publishing
#   tools/check-release.sh <file.dmg> also checks the disk image against the cask
cd "$(dirname "$0")/.." || exit 1
bad=0; ok() { echo "ok    $1"; }; no() { echo "WRONG $1"; bad=1; }
same() { [ "$2" = "$3" ] && ok "$1: $2" || no "$1: found '$2', expected '$3'"; }
p=BrushUp.xcodeproj/project.pbxproj
v=$(sed -n 's/.*MARKETING_VERSION = \(.*\);/\1/p' $p | sort -u); b=$(sed -n 's/.*CURRENT_PROJECT_VERSION = \(.*\);/\1/p' $p | sort -u)
[ "$(echo "$v" | wc -l)" -eq 1 ] && [ "$(echo "$b" | wc -l)" -eq 1 ] && ok "project: $v ($b)" || no "project has several versions: $v / $b"
same "changelog" "$(sed -n 's/^## \([0-9.]*\) .*/\1/p' CHANGELOG.md | head -1)" "$v"
same "cask" "$(sed -n 's/^  version "\(.*\)"/\1/p' Casks/brushup.rb)" "$v"
for f in docs/index.html docs/en/index.html; do same "$f" "$(grep -o 'BrushUp-[0-9.]*\.dmg' $f | sort -u | tr '\n' ' ')" "BrushUp-$v.dmg "; done
for r in HEAD zh-Hans zh-Hant; do
  t=$([ $r = HEAD ] && cat README.md || git show $r:README.md)
  same "news on $r" "$(echo "$t" | grep -m1 -oE '· [0-9]+(\.[0-9]+)+\*\*' | tr -d '·* ')" "$v"
done
last=$(git tag --sort=-v:refname | grep -vx "$v" | head -1)
if [ -n "$last" ]; then
  lb=$(git show "$last:$p" | sed -n 's/.*CURRENT_PROJECT_VERSION = \(.*\);/\1/p' | sort -u)
  [ "$b" -gt "$lb" ] && ok "build number $b is above $last ($lb)" || no "build number $b is not above $last ($lb)"
fi
if [ -n "${1:-}" ]; then
  same "sha256" "$(shasum -a 256 "$1" | cut -d' ' -f1)" "$(sed -n 's/^  sha256 "\(.*\)"/\1/p' Casks/brushup.rb)"
  xcrun stapler validate -q "$1" && ok "notarised" || no "not notarised"
  m=$(mktemp -d); hdiutil attach -quiet -nobrowse -readonly -mountpoint "$m" "$1"
  same "app in the disk image" "$(plutil -extract CFBundleShortVersionString raw "$m/刷百遍.app/Contents/Info.plist") ($(plutil -extract CFBundleVersion raw "$m/刷百遍.app/Contents/Info.plist"))" "$v ($b)"
  spctl -a -t exec "$m/刷百遍.app" 2>/dev/null && ok "Gatekeeper accepts the app" || no "Gatekeeper refuses the app"
  hdiutil detach -quiet "$m"
fi
exit $bad
