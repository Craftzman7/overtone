#!/bin/sh
# Builds Overtone.app. macOS only lets an app use Bluetooth or hear other apps when its bundle says why.
set -eu
cd "$(dirname "$0")"
app=build/Overtone.app/Contents
mkdir -p "$app/MacOS" "$app/Resources"
cp -R fonts icon.icns "$app/Resources/"
blood build overtone.main -o "$app/MacOS/overtone"
cat > "$app/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>local.overtone</string>
  <key>CFBundleName</key><string>Overtone</string>
  <key>CFBundleExecutable</key><string>overtone</string>
  <key>CFBundleIconFile</key><string>icon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.1.0</string>
  <key>ATSApplicationFontsPath</key><string>fonts</string>
  <key>LSMinimumSystemVersion</key><string>15.0</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSBluetoothAlwaysUsageDescription</key><string>Overtone reads and changes the settings on your headphones over Bluetooth.</string>
  <key>NSAudioCaptureUsageDescription</key><string>Overtone measures the bass, mid and treble of what is playing to move its picture. Nothing is saved or sent.</string>
</dict></plist>
PLIST
# macOS ties permissions to the signature, so a lasting certificate keeps them between builds.
# Without one, "-" signs each build as a new app.
id=$(security find-identity -p codesigning | awk '/"Overtone Local Signing"/{print $2; exit}')
codesign --force --sign "${id:--}" build/Overtone.app
echo "Built build/Overtone.app"
