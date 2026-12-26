#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
(cd engine && cargo build --locked --release)
sed '/^@main struct TesseraGridApp/,$d' App/TesseraGrid.swift > "$work/Check.swift"
sed -i '' 's/URL.applicationSupportDirectory/URL(fileURLWithPath: ProcessInfo.processInfo.environment["TG_TEST_STORAGE"]!)/' "$work/Check.swift"
export TG_TEST_STORAGE="$work/experiments"
cat Tests/Bridge.swift >> "$work/Check.swift"
xcrun --sdk macosx swiftc -parse-as-library -O "$work/Check.swift" engine/target/release/libtessera_ios_engine.a -o "$work/check"
for pass in 1 2 3;do
  for direction in forward reverse;do
    echo "Pass $pass $direction"
    if [[ "$direction" == reverse ]];then export TG_REVERSE=1;else unset TG_REVERSE;fi
    "$work/check" "--$direction"
    (cd engine && cargo test --release --locked)
  done
done
