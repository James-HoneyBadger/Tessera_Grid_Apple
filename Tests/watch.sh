#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
swiftc -O Watch/LifeEngine.swift Tests/WatchReference.swift -o "$work/reference"
"$work/reference" engine/fixtures/golly-vectors.json
