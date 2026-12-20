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
swift scripts/icon.swift
iconutil -c icns .build/AuraSync.iconset -o "$app/Contents/Resources/AuraSync.icns"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>app.aurasync.desktop</string>
<key>CFBundleName</key><string>AuraSync</string>
<key>CFBundleExecutable</key><string>AuraSync</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleIconFile</key><string>AuraSync</string>
<key>CFBundleVersion</key><string>2</string>
<key>CFBundleShortVersionString</key><string>2.0</string>
<key>LSUIElement</key><true/>
<key>NSAudioCaptureUsageDescription</key><string>AuraSync analyzes player audio for wallpaper selection and live motion.</string>
<key>NSAppleEventsUsageDescription</key><string>AuraSync reads the current music track and playback position to synchronize your desktop.</string>
</dict></plist>
PLIST
codesign --force --sign - "$app"
codesign --verify "$app"
stage=$(mktemp -d .build/installer.XXXXXX)
ditto "$app" "$stage/AuraSync.app"
ln -s /Applications "$stage/Applications"
hdiutil create -ov -volname AuraSync -srcfolder "$stage" -format UDZO dist/AuraSync.dmg
hdiutil verify dist/AuraSync.dmg
