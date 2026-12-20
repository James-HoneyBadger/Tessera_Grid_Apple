#!/bin/bash
set -eo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cargo build --manifest-path engine/Cargo.toml --locked --release
{
    echo 'import Foundation'
    sed -n '/^@_silgen_name("tg_lab_new")/,/^private final class RuleLab: ObservableObject {/p' App/TesseraGrid.swift | sed '$d'
    cat Tests/ExplorerBookmarks.swift
} > "$work/Check.swift"
rust_target="$CARGO_TARGET_DIR"
if test -z "$rust_target"; then rust_target="engine/target"; fi
swiftc -parse-as-library -O "$work/Check.swift" "$rust_target/release/libtessera_ios_engine.a" -o "$work/check"
"$work/check" "$work/bookmarks.json"
