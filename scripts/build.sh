#!/bin/bash
set -euo pipefail
project_dir="$(cd "$(dirname "$0")/.." && pwd -P)"
build_dir="$project_dir/build"
built_app="$build_dir/AI Usage.app"
rm -rf "$built_app"
mkdir -p "$built_app/Contents/MacOS" "$built_app/Contents/Resources"
cp "$project_dir/Info.plist" "$built_app/Contents/Info.plist"
plutil -insert AIUsageProjectDirectory -string "$project_dir" "$built_app/Contents/Info.plist"
# The script needs Python 3.10+; /usr/bin/python3 is older, so record the one on PATH at build time.
python_path="$(command -v python3)"
"$python_path" -c 'import sys; assert sys.version_info >= (3, 10), sys.version'
plutil -insert AIUsagePython -string "$python_path" "$built_app/Contents/Info.plist"
cp "$project_dir/bin/ai-usage" "$built_app/Contents/Resources/ai-usage"
MACOSX_DEPLOYMENT_TARGET=14.0 xcrun swiftc -swift-version 5 -parse-as-library -O \
    -target "$(uname -m)-apple-macos14.0" \
    -framework AppKit -framework SwiftUI -framework ServiceManagement \
    "$project_dir"/Sources/*.swift -o "$built_app/Contents/MacOS/AIUsage"
iconset="$build_dir/AppIcon.iconset"
mkdir -p "$iconset"
"$built_app/Contents/MacOS/AIUsage" --render-icon "$build_dir/AppIcon.png"
for size in 16 32 128 256 512; do
    sips -z "$size" "$size" "$build_dir/AppIcon.png" --out "$iconset/icon_${size}x${size}.png" >/dev/null
    doubled=$((size * 2))
    sips -z "$doubled" "$doubled" "$build_dir/AppIcon.png" --out "$iconset/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$iconset" -o "$built_app/Contents/Resources/AppIcon.icns"
codesign --force --sign - --requirements '=designated => identifier "eu.timca.aiusage"' "$built_app"
codesign --verify --strict "$built_app"
echo "Built: $built_app"
