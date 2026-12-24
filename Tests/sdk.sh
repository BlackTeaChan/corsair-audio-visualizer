#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p work
clang++ -std=c++17 -DK70_EXTERNAL_SDK -FSDK -c Keyboard.cpp -o work/ExternalKeyboard.o
swiftc -module-cache-path work/cache -Xcc -DK70_EXTERNAL_SDK -import-objc-header Bridge.h \
    SDKInstaller.swift Tests/SDKInstall.swift work/ExternalKeyboard.o -lc++ -o work/sdk-test
work/sdk-test "$@"
