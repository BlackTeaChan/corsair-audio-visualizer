#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p work
sed '/^@main/,$d' Pulse.swift > work/MenuHarness.swift
sed '/^final class Engine/,$d' Engine.swift >> work/MenuHarness.swift
cat Tests/MenuLifecycle.swift >> work/MenuHarness.swift
swiftc -module-cache-path work/cache -import-objc-header Bridge.h Spectrum.swift work/MenuHarness.swift -o work/menu-tests
work/menu-tests | grep "^PASS:"
