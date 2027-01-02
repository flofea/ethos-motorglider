#!/bin/bash
# Baut "build/X-Widgets Updater.app" (Apple Silicon und Intel), nur auf dem Mac.
set -euo pipefail
cd "$(dirname "$0")"
APP="build/X-Widgets Updater.app"
rm -rf build; mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" build/AppIcon.iconset
# -Onone: Mit -O übersprang der Compiler in einem async-Aufruf eine ganze Liste. Tempo ist hier egal.
for arch in arm64 x86_64; do
  xcrun swiftc -Onone -swift-version 5 -parse-as-library -target $arch-apple-macos13.0 Sources/*.swift -o build/$arch &
  pids="${pids:-} $!"
done
for p in $pids; do wait "$p"; done
lipo -create build/arm64 build/x86_64 -output "$APP/Contents/MacOS/XWidgetsUpdater"
for s in 16 32 128 256 512; do
  sips -z $s $s icon.png --out build/AppIcon.iconset/icon_${s}x$s.png >/dev/null
  sips -z $((s*2)) $((s*2)) icon.png --out build/AppIcon.iconset/icon_${s}x$s@2x.png >/dev/null
done
iconutil -c icns build/AppIcon.iconset -o "$APP/Contents/Resources/AppIcon.icns"
cp Info.plist "$APP/Contents/"
# Wie bei den X-Widgets: volle Nummer (27.1.0-dev1) in der App, im System nur 27.1.0
VERSION=$(cat VERSION)
[[ "$VERSION" =~ ^[0-9]{2}\.[0-9]+\.[0-9]+(-(dev|RC)[1-9][0-9]*)?$ ]] || { echo "VERSION ungültig: $VERSION"; exit 1; }
plutil -replace CFBundleShortVersionString -string "${VERSION%%-*}" "$APP/Contents/Info.plist"
plutil -replace CFBundleVersion -string "$(git rev-list --count HEAD 2>/dev/null || echo 1)" "$APP/Contents/Info.plist"
plutil -replace XWVersion -string "$VERSION" "$APP/Contents/Info.plist"
codesign --force --sign - "$APP"
codesign --verify --strict "$APP"
ditto -c -k --keepParent "$APP" "build/x-widgets-updater-$VERSION.zip"
