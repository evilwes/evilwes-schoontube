#!/bin/bash
# SchoonTube.app bouwen op macOS (Apple Silicon, macOS 13+).
# Vereist alleen de Command Line Tools (swiftc), geen volledige Xcode.
# De versie komt uit Info.plist, zodat de workflow nooit aangepast
# hoeft te worden voor een nieuwe versie.
set -euo pipefail
cd "$(dirname "$0")"

VERSIE=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Info.plist)
echo "Versie: $VERSIE"

echo "Logica-tests draaien..."
swiftc SchoonTubeLogic.swift tests/LogicTests.swift -o /tmp/schoontube-logic-tests
/tmp/schoontube-logic-tests

echo "App bouwen..."
rm -rf "SchoonTube.app"
mkdir -p "SchoonTube.app/Contents/MacOS" "SchoonTube.app/Contents/Resources"
swiftc -O -target arm64-apple-macos13.0 main.swift SchoonTubeLogic.swift \
  -o "SchoonTube.app/Contents/MacOS/SchoonTube" \
  -framework SwiftUI -framework AppKit -framework WebKit
cp Info.plist "SchoonTube.app/Contents/Info.plist"

base64 -D -i icon.png.b64 -o /tmp/schoontube-icon.png
rm -rf /tmp/SchoonTubeAppIcon.iconset
mkdir -p /tmp/SchoonTubeAppIcon.iconset
for size in 16 32 64 128 256 512; do
  sips -z $size $size /tmp/schoontube-icon.png --out /tmp/SchoonTubeAppIcon.iconset/icon_${size}x${size}.png >/dev/null
  double=$((size * 2))
  sips -z $double $double /tmp/schoontube-icon.png --out /tmp/SchoonTubeAppIcon.iconset/icon_${size}x${size}@2x.png >/dev/null
done
iconutil -c icns /tmp/SchoonTubeAppIcon.iconset -o "SchoonTube.app/Contents/Resources/AppIcon.icns"
codesign --force --deep --sign - "SchoonTube.app"

echo "DMG maken..."
DMG="SchoonTube-${VERSIE}-macos-arm64.dmg"
rm -rf dmg-src "$DMG"
mkdir -p dmg-src
cp -R "SchoonTube.app" dmg-src/
ln -s /Applications dmg-src/Applications
hdiutil create -volname "SchoonTube" -srcfolder dmg-src -ov -format UDZO "$DMG"
echo "Klaar: SchoonTube.app en $DMG staan in deze map."
