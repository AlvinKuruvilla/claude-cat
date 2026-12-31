#!/bin/bash
# Builds claude-cat and installs it in ~/Applications. Quit a running claude-cat first (right-click > Quit claude-cat).
set -euo pipefail
cd "$(dirname "$0")"
swift build -c release
BIN=.build/release/MochiPet
APP=.build/"claude-cat.app"
rm -rf "$APP"; mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/claude-cat"
strip -S "$APP/Contents/MacOS/claude-cat" # debug info holds this folder's path, and so your user name

cp art/tap.wav "$APP/Contents/Resources/"

ICONS=.build/Mochi.iconset; rm -rf "$ICONS"; mkdir -p "$ICONS"
"$BIN" --icon .build/icon.png
for n in 16 32 128 256 512; do
  sips -z $n $n .build/icon.png --out "$ICONS/icon_${n}x${n}.png" >/dev/null
  sips -z $((n*2)) $((n*2)) .build/icon.png --out "$ICONS/icon_${n}x${n}@2x.png" >/dev/null
done
iconutil -c icns "$ICONS" -o "$APP/Contents/Resources/Mochi.icns"

cat > "$APP/Contents/Info.plist" <<'P'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>local.mochi.pet</string>
<key>CFBundleName</key><string>claude-cat</string>
<key>CFBundleExecutable</key><string>claude-cat</string>
<key>CFBundleIconFile</key><string>Mochi</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>LSUIElement</key><true/>
</dict></plist>
P
codesign --force --sign - "$APP"
mkdir -p ~/Applications
rm -rf ~/Applications/"claude-cat.app"
cp -R "$APP" ~/Applications/
echo "Installed ~/Applications/claude-cat.app"
