#!/usr/bin/env bash
# Build ThirdPour.app, the sample iOS app the visualice-native skill is tested on, for
# the Simulator without an Xcode project: swiftc from Xcode's iOS Simulator SDK, then an
# ad-hoc signature. Needs Xcode (xcode-select pointing at it). The .app is gitignored.
set -euo pipefail
cd "$(dirname "$0")"
APP=build/ThirdPour.app
ARCH=$(uname -m)
rm -rf "$APP"
mkdir -p "$APP"
xcrun -sdk iphonesimulator swiftc -parse-as-library -O \
  -target "$ARCH-apple-ios17.0-simulator" -o "$APP/ThirdPour" src/*.swift
cp Info.plist "$APP/Info.plist"
codesign --force --sign - "$APP" >/dev/null 2>&1
echo "built $(pwd)/$APP"
