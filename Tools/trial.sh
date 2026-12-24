#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
mkdir -p Build/Check.bundle/Contents/MacOS Build/Check.bundle/Contents/Resources
cp Build/plan.json Build/Check.bundle/Contents/Resources/
xcrun swiftc -D LOCAL_CHECK Build/PlanHash.swift Sources/Patch.swift Tools/Trial.swift -o Build/Check.bundle/Contents/MacOS/Check
Build/Check.bundle/Contents/MacOS/Check "$@"
