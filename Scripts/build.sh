#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export CLANG_MODULE_CACHE_PATH="${CLANG_MODULE_CACHE_PATH:-$PWD/work/cache}"
mkdir -p "$CLANG_MODULE_CACHE_PATH" outputs
app=outputs/Kito.app
dest="$app/Contents"
mkdir -p "$dest/"{MacOS,Resources}
swiftc -swift-version 5 -O -target arm64-apple-macosx15.0 -module-name Kito App/*.swift DesignSystem/*.swift Audio/*.swift ComputerUse/*.swift Intelligence/*.swift -o "$dest/MacOS/Kito"
cp Resources/Info.plist "$dest/"
cp Resources/{AppIcon.icns,Menu.png} "$dest/Resources/"
bash Scripts/release.sh "$app"
