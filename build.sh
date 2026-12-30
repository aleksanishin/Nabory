#!/bin/bash
set -eu
cd "$(dirname "$0")"
app="$PWD/dist/Nabory.app"
mkdir -p .build/Smena.iconset "$app/Contents/MacOS" "$app/Contents/Resources"
export MACOSX_DEPLOYMENT_TARGET=13.0
if [[ ! -f "$app/Contents/Resources/Smena.icns" || Resources/Icon.swift -nt "$app/Contents/Resources/Smena.icns" ]]; then
xcrun swiftc -module-cache-path "$PWD/.build/cache" Resources/Icon.swift -o .build/icon
.build/icon
iconutil -c icns .build/Smena.iconset -o "$app/Contents/Resources/Smena.icns"
fi
cp Resources/Nabory.wav "$app/Contents/Resources/"
cp Resources/Info.plist "$app/Contents/"
for lang in en ru es; do
  mkdir -p "$app/Contents/Resources/$lang.lproj"
  cp "Resources/$lang.lproj/InfoPlist.strings" "$app/Contents/Resources/$lang.lproj/"
done
plutil -lint "$app/Contents/Info.plist"
xcrun swiftc -module-cache-path "$PWD/.build/cache" -Osize -whole-module-optimization Sources/*.swift -o "$app/Contents/MacOS/Smena"
identity="Apple Development: Aleksandr Anishin (H796DMJWRC)"
if security find-identity -v -p codesigning | grep -F "$identity" >/dev/null; then
  codesign --force --sign "$identity" --options runtime --timestamp=none "$app"
else
  codesign --force --sign - --options runtime "$app"
fi
codesign --verify --strict --verbose "$app"
du -sh "$app"
