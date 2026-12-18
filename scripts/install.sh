#!/bin/bash
set -euo pipefail
project_dir="$(cd "$(dirname "$0")/.." && pwd -P)"
"$project_dir/scripts/build.sh"
destination="$HOME/Applications/AI Usage.app"
pkill -f '/AI Usage.app/Contents/MacOS/AIUsage' || true
mkdir -p "$HOME/Applications"
rm -rf "$destination"
ditto "$project_dir/build/AI Usage.app" "$destination"
codesign --verify --strict "$destination"
open "$destination"
echo "Installed and opened: $destination"
