#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
export MACOSX_DEPLOYMENT_TARGET
MACOSX_DEPLOYMENT_TARGET=$(plutil -extract LSMinimumSystemVersion raw Info.plist)
[[ -f SDK/iCUESDK.framework/Headers/iCUESDK.h ]] || { echo "Missing iCUE SDK headers. See README.md." >&2; exit 1; }
mkdir -p build
root=$(mktemp -d "${TMPDIR:-/tmp}/K70Release.XXXXXX")
trap 'rm -rf -- "$root"' EXIT
app="$root/image/K70 Pulse.app"
exe="$app/Contents/MacOS/K70Pulse"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Info.plist "$app/Contents/"
python3 assets.py "$app/Contents/Resources"
for arch in arm64 x86_64; do
    target="$arch-apple-macosx$MACOSX_DEPLOYMENT_TARGET"
    clang++ -target "$target" -O2 -std=c++17 -fobjc-arc -c Playback.mm -o "$root/Playback.o"
    clang++ -target "$target" -O2 -std=c++17 -DK70_EXTERNAL_SDK -FSDK -c Keyboard.cpp -o "$root/Keyboard.o"
    swiftc -target "$target" -O -whole-module-optimization -module-cache-path "${PULSE_CACHE:-$root/cache}" \
        -D K70_EXTERNAL_SDK -Xcc -DK70_EXTERNAL_SDK -import-objc-header Bridge.h \
        Spectrum.swift Engine.swift Pulse.swift SDKInstaller.swift "$root/Playback.o" "$root/Keyboard.o" \
        -framework CoreAudio -lc++ -o "$root/$arch"
done
lipo -create "$root/arm64" "$root/x86_64" -output "$exe"
lipo "$exe" -verify_arch arm64 x86_64
if otool -arch all -L "$exe" | grep -i iCUESDK; then exit 1; fi
./sign-local.sh "$app"
ln -s /Applications "$root/image/Applications"
dmg="build/K70-Pulse-$version-macOS-Universal.dmg"
hdiutil create -fs HFS+ -volname "K70 Pulse $version" -srcfolder "$root/image" -format UDZO "$dmg"
hdiutil verify "$dmg"
shasum -a 256 "$dmg"
