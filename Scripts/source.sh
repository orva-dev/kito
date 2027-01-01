#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p outputs
stage=$(mktemp -d /tmp/kito-source.XXXXXX)
trap 'rm -rf "$stage"' EXIT
mkdir -p "$stage/Kito/Kito.xcodeproj"
cp -R App Audio ComputerUse DesignSystem Intelligence Resources Scripts Tests docs .github .gitignore LICENSE *.md "$stage/Kito/"
cp Kito.xcodeproj/project.pbxproj "$stage/Kito/Kito.xcodeproj/"
(cd "$stage" && zip -Xqr Kito-source.zip Kito -x '*/.DS_Store')
cp "$stage/Kito-source.zip" outputs/
