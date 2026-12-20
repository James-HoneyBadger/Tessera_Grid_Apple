#!/bin/bash
# Use only disposable, already booted simulators. Runs install and launch the test app.
set -eu
cd "$(dirname "$0")/.."
: "${1:?Pass a booted simulator UDID}"
work=$(mktemp -d)
echo "Test workspace $work"
(cd engine && cargo build --release --locked --target aarch64-apple-ios-sim)
cp -R App Watch LICENSE TesseraGrid.xcodeproj "$work/"
cp Tests/GridUITests.swift "$work/"
ln -s "$PWD/engine" "$work/engine"
(cd "$work" && python3 "$OLDPWD/Tests/make_ui_project.py" &&
  xcodebuild test -project TesseraGrid.xcodeproj -scheme GridUITests \
    -destination "platform=iOS Simulator,id=$1" -derivedDataPath "$work/DD" \
    -parallel-testing-enabled NO)
