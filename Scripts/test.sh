#!/bin/bash
# Runs the unit tests: with `swift test` if Xcode is installed, otherwise by compiling
# them against the small XCTest stand-in in Scripts/xctest-shim.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
if xcodebuild -version >/dev/null 2>&1; then exec swift test --package-path "$ROOT"; fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
cd "$TMP"
{
    echo 'import XCTest'
    # One line per test: "try Class().testName()"
    awk '/^(final )?class .*: XCTestCase/ { sub(/^final /, ""); split($2, c, ":"); name = c[1] }
         /^    func test[A-Za-z0-9_]*\(\)/ { split($2, f, "("); print "try " name "()." f[1] "()"; n++ }
         END { print "print(\"" n " tests, \\(checks) checks, \\(failures) failures\")" }' \
        "$ROOT"/Tests/GlowCastCoreTests/*.swift
    echo 'exit(failures == 0 ? 0 : 1)'
} > main.swift
LIB=(-swift-version 6 -emit-module -emit-library -static)
swiftc "${LIB[@]}" -module-name XCTest "$ROOT/Scripts/xctest-shim/XCTest.swift" -o libXCTest.a &
XCTEST=$!
swiftc "${LIB[@]}" -enable-testing -module-name GlowCastCore "$ROOT"/Sources/GlowCastCore/*.swift -o libGlowCastCore.a
wait "$XCTEST"
swiftc -swift-version 6 -suppress-warnings -module-name Tests main.swift "$ROOT"/Tests/GlowCastCoreTests/*.swift \
    -I . -L . -lXCTest -lGlowCastCore -o tests
./tests
