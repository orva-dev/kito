#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p outputs work
stage=$(mktemp -d /tmp/kito-release.XXXXXX)
trap 'rm -rf "$stage"' EXIT
mkdir "$stage/mount"
app="$stage/mount/Kito.app"
ditto --noextattr --norsrc "${1:-outputs/Kito.app}" "$app"
codesign --force --sign - "$app"
codesign --verify --strict --deep --verbose=2 "$app"
ditto -c -k --keepParent --norsrc "$app" "$stage/Kito-macOS-arm64.zip"
cp "$stage/Kito-macOS-arm64.zip" outputs/
ditto --noextattr --norsrc "$app" outputs/Kito.app
ln -s /Applications "$stage/mount/Applications"
hdiutil makehybrid -hfs -hfs-volume-name Kito -o "$stage/raw.dmg" "$stage/mount"
hdiutil convert "$stage/raw.dmg" -format UDZO -o "$stage/Kito-macOS-arm64.dmg"
hdiutil verify "$stage/Kito-macOS-arm64.dmg"
cp "$stage/Kito-macOS-arm64.dmg" outputs/
