#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
mkdir -p dist
swift build -c release
bin=$(swift build -c release --show-bin-path)
app="dist/AuraSync.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin/AuraSync" "$app/Contents/MacOS/"
ditto "$bin/AuraSync_AuraSync.bundle" "$app/Contents/Resources/AuraSync_AuraSync.bundle"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>app.aurasync.desktop</string>
<key>CFBundleName</key><string>AuraSync</string>
<key>CFBundleExecutable</key><string>AuraSync</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>1</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>LSUIElement</key><true/>
<key>NSAudioCaptureUsageDescription</key><string>AuraSync analyzes Spotify audio for wallpaper selection and live motion.</string>
<key>NSAppleEventsUsageDescription</key><string>AuraSync reads the current Spotify track and playback position to synchronize your desktop.</string>
</dict></plist>
PLIST
codesign --force --sign - "$app"
codesign --verify "$app"
