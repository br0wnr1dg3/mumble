#!/bin/zsh
# Builds Mumble.app and installs it to /Applications.
set -e
cd "$(dirname "$0")"
swift build -c release
APP="${APP:-/Applications/Mumble.app}"
mkdir -p "$APP/Contents/MacOS"
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>local.mumble.app</string>
<key>CFBundleName</key><string>Mumble</string>
<key>CFBundleExecutable</key><string>Mumble</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>26.0</string>
<key>LSUIElement</key><true/>
<key>NSMicrophoneUsageDescription</key><string>Mumble listens only while you are dictating.</string>
<key>NSSpeechRecognitionUsageDescription</key><string>Mumble turns your speech into text on this Mac.</string>
</dict></plist>
PLIST
cp -f "$(swift build -c release --show-bin-path)/Mumble" "$APP/Contents/MacOS/Mumble.new"
mv -f "$APP/Contents/MacOS/Mumble.new" "$APP/Contents/MacOS/Mumble"
codesign --force --sign - "$APP"
echo "Installed $APP"
