#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export MACOSX_DEPLOYMENT_TARGET=14.2
root=work/signing
mkdir -p "$root"
for v in 1 2; do
    app="$root/v$v/K70 Pulse Test.app"
    mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
    cp 'build/K70 Pulse.app/Contents/Resources/Pulse.icns' "$app/Contents/Resources/"
    plist="$app/Contents/Info.plist"
    cp Info.plist "$plist"
    plutil -replace CFBundleName -string 'K70 Pulse Test' "$plist"
    plutil -replace CFBundleExecutable -string K70PulseTest "$plist"
    plutil -replace CFBundleIdentifier -string local.blackteachan.K70Pulse.AudioUpdateTest "$plist"
    plutil -replace CFBundleVersion -string "$v" "$plist"
    plutil -replace CFBundleShortVersionString -string "$v.0" "$plist"
    plutil -replace NSAudioCaptureUsageDescription -string '测试更新后能否继续读取播放音频，只统计有声帧数，不保存声音。' "$plist"
    clang++ -I. -O2 -std=c++17 -fobjc-arc -DPROBE_BUILD="$v" -framework AppKit -framework CoreAudio Tests/AudioUpdate.mm Playback.mm -o "$app/Contents/MacOS/K70PulseTest"
    ./sign-local.sh "$app" local.blackteachan.K70Pulse.AudioUpdateTest
done
./Tests/check-update.sh "$root/v1/K70 Pulse Test.app" "$root/v2/K70 Pulse Test.app"
