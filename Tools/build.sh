#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
export DEVELOPER_DIR="/Applications/Xcode.app/Contents/Developer"
codesign --verify --strict -R='identifier "com.apple.dt.Xcode" and anchor apple generic' /Applications/Xcode.app
python3 -B Tools/catalog.py
stage=$(mktemp -d "$PWD/Build/Release.XXXXXX")
trap 'rm -rf "$stage"' EXIT
app="$stage/Xcode 原位汉化助手 2.0.2.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
xcrun swift Tools/Icon.swift "$stage/Assistant.iconset"
iconutil -c icns "$stage/Assistant.iconset" -o "$app/Contents/Resources/Assistant.icns"
for arch in arm64 x86_64
do
    xcrun swiftc -target "$arch-apple-macos14.0" -Osize -whole-module-optimization \
        Build/PlanHash.swift Sources/Patch.swift Sources/Worker.swift Sources/Manager.swift \
        -o "$stage/$arch"
done
binary="$app/Contents/MacOS/XcodeZHInPlace"
xcrun lipo -create "$stage/arm64" "$stage/x86_64" -output "$binary"
xcrun strip -x "$binary"
cp Build/plan.json Licenses/Xcode-zh-MIT-LICENSE.txt "$app/Contents/Resources/"
cp Sources/Info.plist "$app/Contents/Info.plist"
plutil -lint "$app/Contents/Info.plist"
if [ -n "${SIGN_IDENTITY:-}" ]
then
    codesign --force --sign "$SIGN_IDENTITY" --options runtime --timestamp "$app"
else
    codesign --force --sign - "$app"
fi
codesign --verify --strict "$app"
mkdir -p Dist
if [ -d "Dist/Xcode 原位汉化助手 2.0.2.app" ]
then
    mv "Dist/Xcode 原位汉化助手 2.0.2.app" "$stage/previous.app"
fi
mv "$app" Dist/
ditto -c -k --keepParent --norsrc "Dist/Xcode 原位汉化助手 2.0.2.app" "$stage/app.zip"
mv "$stage/app.zip" Dist/XcodeZH-InPlace-2.0.2-macOS.zip
