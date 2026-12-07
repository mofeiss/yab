#!/bin/bash
# Package a local Yab Dev with the intact Chromium runtime from a Yab release.
# Usage: bash scripts/cef/package-release-core.sh LOCAL_DEV_APP OFFICIAL_APP NEW_APP
set -euo pipefail
embed_core() {
  local contents="$1/Contents" app="$2"
  codesign --verify --deep --strict -R='anchor apple generic and identifier "dev.serafim.fast" and certificate leaf[subject.OU] = "25UG4QYN9F"' "$1"
  test -x "$contents/Frameworks/YabCore.app/Contents/MacOS/YabCore"
  test -e "$contents/Frameworks/Chromium Embedded Framework.framework/Chromium Embedded Framework"
  ditto "$contents/Frameworks" "$app/Contents/Frameworks"
  ln -s ../Frameworks/YabCore.app/Contents/MacOS/YabCore "$app/Contents/MacOS/YabCore"
  cp "$contents/Resources/CEF-LICENSE.txt" "$app/Contents/Resources/"
}

# build.sh calls this after signing its own nested code and before sealing the app.
if [ "$#" = 2 ] && [ "$1" = --embed-pinned ]; then
  name=yab-0.51.0-202611200740.dmg
  sha=fe331fb3d268075f0abce1afe757bfd0be7d1a7735bbcb63bafa8e89d4963fa3
  tmp="$(mktemp -d)"
  mounted=0
  cleanup() {
    if [ "$mounted" = 1 ]; then hdiutil detach "$tmp/image" >/dev/null || return; fi
    rm -rf "$tmp"
  }
  trap cleanup EXIT
  cache="$HOME/Library/Caches/yab-release-core/$name"
  dmg="${YAB_RELEASE_DMG:-$HOME/Downloads/$name}"
  if [ -z "${YAB_RELEASE_DMG:-}" ] && [ ! -f "$dmg" ]; then
    dmg="$cache"
    if [ ! -f "$cache" ]; then
      curl -fL --retry 2 --proto '=https' --proto-redir '=https' -o "$tmp/download" \
        "https://8hauzhgbhxiipn9a.public.blob.vercel-storage.com/releases/$name"
      [ "$(shasum -a 256 < "$tmp/download" | cut -d' ' -f1)" = "$sha" ] || { echo 'Chromium download checksum mismatch' >&2; exit 1; }
      mkdir -p "$(dirname "$cache")"
      mv "$tmp/download" "$cache"
    fi
  fi
  [ -f "$dmg" ] && [ "$(shasum -a 256 < "$dmg" | cut -d' ' -f1)" = "$sha" ] || { echo "Missing or invalid Chromium release: $dmg" >&2; exit 1; }
  mkdir "$tmp/image"
  hdiutil attach -readonly -nobrowse -mountpoint "$tmp/image" "$dmg" >/dev/null
  mounted=1
  embed_core "$tmp/image/Open yab.app/Contents/Resources/Payload/yab.app" "$2"
  echo "Chromium: embedded signed runtime from $name"
  exit 0
fi
[ "$#" = 3 ] || { echo "usage: $0 LOCAL_DEV_APP OFFICIAL_APP NEW_APP" >&2; exit 2; }
local_app="$1" release="$2" out="$3"
[ ! -e "$out" ] && [ ! -L "$out" ] || { echo "Output already exists: $out" >&2; exit 1; }
[ "$(plutil -extract CFBundleIdentifier raw "$local_app/Contents/Info.plist")" = dev.serafim.fast.dev ]
[ ! -e "$local_app/Contents/Frameworks" ] || { echo 'Start with a plain Yab Dev build' >&2; exit 1; }
# Keep the helper, its matching framework and its subprocesses signed as shipped.
stage="$(mktemp -d "$(dirname "$out")/.yab-chromium.XXXXXX")"
trap 'rm -rf "$stage"' EXIT
app="$stage/yab Dev.app"
ditto "$local_app" "$app"
embed_core "$release" "$app"
codesign --force --sign - "$app"
codesign --verify --deep --strict "$app"
mv "$app" "$out"
printf 'Built: %s\n' "$out"
