#!/bin/bash
# Builds dist/Antardrashti.dmg from index.html. Needs Xcode (or its command line tools),
# Google Chrome (draws the icon) and Python 3. Works on Apple silicon and Intel Macs.
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION="${VERSION:-1.8.1}"
OUT="$PWD/dist"; WORK="$OUT/work"; APP="$WORK/Antardrashti.app"
CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
rm -rf "$WORK"; mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$WORK/icon.iconset"

draw() { # svg, width, height, scale, png
  printf '<body style="margin:0"><img src="file://%s" style="display:block;width:%spx;height:%spx">' "$PWD/mac/$1" "$2" "$3" > "$WORK/draw.html"
  "$CHROME" --headless=new --user-data-dir="$WORK/chrome" --allow-file-access-from-files --hide-scrollbars --default-background-color=00000000 \
    --force-device-scale-factor="$4" --window-size="$2,$3" --screenshot="$5" "file://${WORK// /%20}/draw.html" 2>/dev/null
}
draw icon.svg 1024 1024 1 "$WORK/icon.png"
draw icon-small.svg 1024 1024 1 "$WORK/icon-small.png" # a slightly heavier pen, so the smallest sizes stay readable
for s in 16 32 128 256 512; do
  art="$WORK/icon.png"; [ $s -le 32 ] && art="$WORK/icon-small.png"
  sips -z $s $s "$art" --out "$WORK/icon.iconset/icon_${s}x${s}.png" >/dev/null
  sips -z $((s*2)) $((s*2)) "$art" --out "$WORK/icon.iconset/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$WORK/icon.iconset" -o "$APP/Contents/Resources/AppIcon.icns"
draw dmg-background.svg 640 400 1 "$WORK/bg.png"
draw dmg-background.svg 640 400 2 "$WORK/bg@2x.png"

cp index.html LICENSE PRIVACY.md THIRD-PARTY-NOTICES.md "$APP/Contents/Resources/"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>Antardrashti</string>
  <key>CFBundleDisplayName</key><string>Antardrashti</string>
  <key>CFBundleIdentifier</key><string>com.satsangtracker.app</string>
  <key>CFBundleExecutable</key><string>SatsangTracker</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$VERSION</string>
  <key>LSMinimumSystemVersion</key><string>13.3</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.lifestyle</string>
  <key>NSHumanReadableCopyright</key><string>An unofficial personal project, not made or endorsed by BAPS or Apple. Photos and handwriting © BAPS Swaminarayan Sanstha. Privacy, terms and credits are in Settings.</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSFaceIDUsageDescription</key><string>Used to confirm it's you when you reset a forgotten PIN.</string>
</dict></plist>
PLIST
plutil -lint "$APP/Contents/Info.plist" >/dev/null
for arch in arm64 x86_64; do
  xcrun swiftc -O -swift-version 5 ${TESTING:+-D TESTING} -target "$arch-apple-macosx13.3" mac/main.swift mac/panel.swift mac/update.swift -o "$WORK/bin-$arch" &
done
wait
lipo -create "$WORK/bin-arm64" "$WORK/bin-x86_64" -output "$APP/Contents/MacOS/SatsangTracker"

# Without a Developer ID this is an ad-hoc signature: the app runs, but macOS asks people
# to approve it the first time. Set SIGN_ID to a "Developer ID Application" identity to change that.
if [ -n "${SIGN_ID:-}" ]; then codesign --force --options runtime --timestamp --sign "$SIGN_ID" "$APP"
else codesign --force --sign - "$APP"; fi
codesign --verify --strict "$APP"
if [ -n "${TESTING:-}" ]; then echo "Test build: $APP"; exit 0; fi

[ -x "$OUT/venv/bin/dmgbuild" ] || { python3 -m venv "$OUT/venv"; "$OUT/venv/bin/pip" -q install dmgbuild==2.0.0; }
rm -f "$OUT/Antardrashti.dmg"
"$OUT/venv/bin/dmgbuild" -s mac/dmg.py -D app="$APP" -D icon="$APP/Contents/Resources/AppIcon.icns" -D background="$WORK/bg.png" "Antardrashti" "$OUT/Antardrashti.dmg" >/dev/null
echo "Built $OUT/Antardrashti.dmg"
