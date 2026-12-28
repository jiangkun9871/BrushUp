#!/bin/bash
# Builds, signs, notarises and packs the Mac app, then updates the cask and the website.
# First raise MARKETING_VERSION and CURRENT_PROJECT_VERSION and write the changelog and the news.
# Needs a Developer ID certificate, dmgbuild (see dmg/make.sh), and a notary login saved with
#   xcrun notarytool store-credentials brushup
# It publishes nothing. Result: build/BrushUp-<version>.dmg
set -euo pipefail
cd "$(dirname "$0")/.."
profile=${NOTARY_PROFILE:-brushup} id=io.github.jiangkun9871.brushup out=$PWD/build
v=$(sed -n 's/.*MARKETING_VERSION = \(.*\);/\1/p' BrushUp.xcodeproj/project.pbxproj | sort -u)
git rev-parse -q --verify "refs/tags/$v" >/dev/null && { echo "$v is already released: raise the version first" >&2; exit 1; }
cert=$(security find-identity -v -p codesigning | sed -n 's/.*) \([0-9A-F]*\) "Developer ID Application.*/\1/p' | head -1)
[ -n "$cert" ] || { echo "No Developer ID Application certificate" >&2; exit 1; }
notarise() { # notarytool can exit 0 for a rejected file, so read the status
  xcrun notarytool submit "$1" --keychain-profile "$profile" --wait | tee "$out/notary.log"
  grep -q 'status: Accepted' "$out/notary.log"
}
mkdir -p "$out"; app=$out/app/刷百遍.app dmg=$out/BrushUp-$v.dmg
xcodebuild -quiet -project BrushUp.xcodeproj -scheme BrushUp -configuration Release \
  -destination 'generic/platform=macOS,variant=Mac Catalyst' -derivedDataPath "$out/dd" CONFIGURATION_BUILD_DIR="$out/app" \
  ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO PRODUCT_BUNDLE_IDENTIFIER=$id CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= clean build
codesign --force --sign "$cert" --options runtime --timestamp --identifier $id "$app"
ditto -c -k --keepParent --norsrc "$app" "$out/submit.zip"
notarise "$out/submit.zip"; xcrun stapler staple -q "$app"
tools/dmg/make.sh "$app" "$dmg"
codesign --sign "$cert" --timestamp "$dmg"
notarise "$dmg"; xcrun stapler staple -q "$dmg"
sha=$(shasum -a 256 "$dmg" | cut -d' ' -f1)
sed -i '' "s/^  version \".*\"/  version \"$v\"/; s/^  sha256 \".*\"/  sha256 \"$sha\"/" Casks/brushup.rb
"${PYTHON:-python3}" tools/site.py "$v"
tools/check-release.sh "$dmg"
