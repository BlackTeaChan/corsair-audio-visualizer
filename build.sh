#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
out="${1:-build/K70 Pulse.app}"
if [[ ! -f SDK/iCUESDK.framework/Headers/iCUESDK.h || ! -f SDK/iCUESDK.framework/iCUESDK ]]; then
    echo "请按 README.md 的构建说明将 iCUESDK.framework 放入 SDK/ 目录。" >&2
    exit 1
fi
build=$(mktemp -d "${TMPDIR:-/tmp}/K70Build.XXXXXX")
trap 'rm -rf -- "$build"' EXIT
staged="$build/K70 Pulse.app"
app="$staged/Contents"
mkdir -p "$app/MacOS" "$app/Resources" "$app/Frameworks"
cp Info.plist "$app/"
ditto SDK/iCUESDK.framework "$app/Frameworks/iCUESDK.framework"
python3 assets.py "$app/Resources"
MACOSX_DEPLOYMENT_TARGET=$(plutil -extract LSMinimumSystemVersion raw Info.plist)
export MACOSX_DEPLOYMENT_TARGET
clang++ -O2 -std=c++17 -fobjc-arc -c Playback.mm -o "$build/Playback.o"
clang++ -O2 -std=c++17 -FSDK -c Keyboard.cpp -o "$build/Keyboard.o"
swiftc -target "$(uname -m)-apple-macosx$MACOSX_DEPLOYMENT_TARGET" -O -whole-module-optimization -module-cache-path "${PULSE_CACHE:-$build/cache}" -import-objc-header Bridge.h Spectrum.swift Engine.swift Pulse.swift "$build/Playback.o" "$build/Keyboard.o" -FSDK -framework iCUESDK -framework CoreAudio -lc++ -Xlinker -rpath -Xlinker @executable_path/../Frameworks -o "$app/MacOS/K70Pulse"
./sign-local.sh "$staged"
# 已有稳定签名的产物只能用相互兼容的身份更新。
if [[ -e "$out" ]]; then
    test "$(/usr/bin/plutil -extract CFBundleIdentifier raw "$out/Contents/Info.plist")" = local.blackteachan.K70Pulse
    previous=$(/usr/bin/codesign -d -r- "$out" 2>&1)
    if [[ "$previous" == *"designated => identifier"* ]]; then
        dr=$(echo "$previous" | sed -n 's/^designated => //p')
        if ! /usr/bin/codesign -d -r- "$staged" 2>&1 | grep -q '^designated => identifier'; then
            echo "请使用原签名身份更新，或指定其他输出路径。" >&2
            exit 1
        fi
        /usr/bin/codesign --verify --strict --deep -R="$dr" "$staged"
        newdr=$(/usr/bin/codesign -d -r- "$staged" 2>&1 | sed -n 's/^designated => //p')
        /usr/bin/codesign --verify --strict --deep -R="$newdr" "$out"
    fi
fi
ditto "$staged" "$out"
/usr/bin/codesign --verify --strict --deep "$out"
