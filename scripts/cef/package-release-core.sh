#!/bin/bash
# Package a local Yab Dev with the intact Chromium runtime from a Yab release.
# Usage: bash scripts/cef/package-release-core.sh LOCAL_DEV_APP OFFICIAL_APP NEW_APP
set -euo pipefail
[ "$#" = 3 ] || { echo "usage: $0 LOCAL_DEV_APP OFFICIAL_APP NEW_APP" >&2; exit 2; }
local_app="$1" release="$2" out="$3"
[ ! -e "$out" ] && [ ! -L "$out" ] || { echo "Output already exists: $out" >&2; exit 1; }
[ "$(plutil -extract CFBundleIdentifier raw "$local_app/Contents/Info.plist")" = dev.serafim.fast.dev ]
[ ! -e "$local_app/Contents/Frameworks" ] || { echo 'Start with a plain Yab Dev build' >&2; exit 1; }
contents="$release/Contents"
codesign --verify --deep --strict -R='anchor apple generic and identifier "dev.serafim.fast" and certificate leaf[subject.OU] = "25UG4QYN9F"' "$release"
test -x "$contents/Frameworks/YabCore.app/Contents/MacOS/YabCore"
test -e "$contents/Frameworks/Chromium Embedded Framework.framework/Chromium Embedded Framework"
# Keep the helper, its matching framework and its subprocesses signed as shipped.
stage="$(mktemp -d "$(dirname "$out")/.yab-chromium.XXXXXX")"
trap 'rm -rf "$stage"' EXIT
app="$stage/yab Dev.app"
ditto "$local_app" "$app"
ditto "$contents/Frameworks" "$app/Contents/Frameworks"
ln -s ../Frameworks/YabCore.app/Contents/MacOS/YabCore "$app/Contents/MacOS/YabCore"
cp "$contents/Resources/CEF-LICENSE.txt" "$app/Contents/Resources/"
codesign --force --sign - "$app"
codesign --verify --deep --strict "$app"
mv "$app" "$out"
printf 'Built: %s\n' "$out"
