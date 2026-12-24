#!/bin/bash
# Đóng gói dist/LinuxCast-<phiên bản>.dmg, kèm lối tắt tới Applications.
set -euo pipefail
cd "$(dirname "$0")/.."

scripts/make-app.sh
version=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" dist/LinuxCast.app/Contents/Info.plist)
dmg="dist/LinuxCast-$version.dmg"

staging=$(mktemp -d)
trap 'rm -rf "$staging"' EXIT
cp -R dist/LinuxCast.app LICENSE "$staging/"
ln -s /Applications "$staging/Applications"
hdiutil create -quiet -ov -volname LinuxCast -srcfolder "$staging" -format UDZO "$dmg"
echo "Done: $dmg"
