#!/bin/bash
# Đóng gói dist/LinuxCast.app (arm64 + x86_64, ký ad-hoc).
# Build từng kiến trúc rồi ghép bằng lipo: `swift build --arch A --arch B` cần Xcode đầy đủ.
set -euo pipefail
cd "$(dirname "$0")/.."

app=dist/LinuxCast.app
pids=()
for arch in arm64 x86_64; do
    swift build -c release --product LinuxCast --triple "$arch-apple-macosx13.0" --scratch-path ".build-$arch" &
    pids+=($!)
done
for pid in "${pids[@]}"; do wait "$pid"; done

rm -rf "$app"
mkdir -p "$app/Contents/MacOS"
lipo -create -output "$app/Contents/MacOS/LinuxCast" \
    .build-arm64/release/LinuxCast .build-x86_64/release/LinuxCast

cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key><string>LinuxCast</string>
    <key>CFBundleIdentifier</key><string>local.linuxcast</string>
    <key>CFBundleName</key><string>LinuxCast</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>1.1.0</string>
    <key>CFBundleVersion</key><string>3</string>
    <key>LSMinimumSystemVersion</key><string>13.0</string>
    <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST

codesign --force --sign - "$app"
echo "Done: $app"
