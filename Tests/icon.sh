#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p work
folder=$(mktemp -d work/icon-test.XXXXXX)
iconutil -c iconset -o "$folder/Pulse.iconset" "${1:-build/K70 Pulse.app/Contents/Resources/Pulse.icns}"
swiftc -module-cache-path work/cache Tests/icon.swift -o "$folder/check"
"$folder/check" "$folder/Pulse.iconset"
