#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
stage=$(mktemp -d "$PWD/Build/PathCheck.XXXXXX")
trap 'rm -rf "$stage"' EXIT
ditto -x -k Dist/XcodeZH-InPlace-2.0.1-macOS.zip "$stage"
xcrun swiftc Build/PlanHash.swift Sources/Patch.swift Sources/Worker.swift Tools/PathCheck.swift -o "$stage/Test"
"$stage/Test" "$stage"
