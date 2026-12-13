#!/usr/bin/env bash
# Build ThirdPour.app, the sample macOS app the visualice-native skill is tested on,
# without an Xcode project: swiftc, then an ad-hoc signature. Needs swiftc (Xcode or the
# Command Line Tools). The .app is gitignored.
set -euo pipefail
cd "$(dirname "$0")"
APP=build/ThirdPour.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
swiftc -parse-as-library -O -target "$(uname -m)-apple-macos14.0" \
  -o "$APP/Contents/MacOS/ThirdPour" src/*.swift
cp Info.plist "$APP/Contents/Info.plist"
codesign --force --sign - "$APP" >/dev/null 2>&1
echo "built $(pwd)/$APP"
