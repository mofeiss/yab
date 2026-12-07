#!/bin/bash
# Builds this checkout as the browser that ships and puts it where that app
# lives, /Applications/yab.app, so what you change here is the browser you
# use: same folder, same cookies, same settings (build.sh's
# YAB_SHIPPING_IDENTITY).
#
#   ./upgrade.sh          build, replace /Applications/yab.app, open it
#
# Quit only after the replacement is on disk and verified.
set -euo pipefail
cd "$(dirname "$0")"

APP="/Applications/yab.app"
BUILT="build/yab Dev.app"
BUNDLE="dev.serafim.fast"
MAIN="$APP/Contents/MacOS/yab"

running() { pgrep -f "^$MAIN$" >/dev/null 2>&1; }

# SwiftPM reads the manifest with the Xcode toolchain; Command Line Tools
# alone ships a PackageDescription without the settings this package uses.
if [ -d /Applications/Xcode.app ]; then
  export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
fi

[ "$(uname -m)" = arm64 ] || { echo 'This Chromium install requires Apple silicon' >&2; exit 1; }
YAB_CEF=0 YAB_SHIPPING_IDENTITY=1 ./build.sh
stage="$(mktemp -d /Applications/.yab-install.XXXXXX)"
trap 'rm -rf "$stage"' EXIT
next="$stage/yab.app"
ditto "$BUILT" "$next"
test -x "$next/Contents/MacOS/yab"
test "$(plutil -extract CFBundleIdentifier raw "$next/Contents/Info.plist")" = "$BUNDLE"
test -x "$next/Contents/MacOS/YabCore"
test -f "$next/Contents/Frameworks/Chromium Embedded Framework.framework/Chromium Embedded Framework"
codesign --verify --deep --strict "$next"
codesign --verify --deep --strict -R='anchor apple generic and certificate leaf[subject.OU] = "25UG4QYN9F"' "$next/Contents/Frameworks/YabCore.app"

# Quit the browser this replaces, and let it write what it has.
if running; then
  # By path: the copy there now may be a build with another id, and it is
  # the one that has to go.
  osascript -e "tell application \"$APP\" to quit" >/dev/null 2>&1 || true
  for _ in $(seq 1 40); do
    running || break
    sleep 0.25
  done
  if running; then
    echo "yab did not quit: quit it (⌘Q) and run this again" >&2
    exit 1
  fi
fi

# The staged app is on the same volume, so an unsuccessful swap leaves the
# installed app intact. After a successful swap the old copy is in stage.
if [ -d "$APP" ]; then
  /usr/bin/python3 - "$next" "$APP" <<'PY'
import ctypes, os, sys
swap = ctypes.CDLL(None, use_errno=True).renamex_np
if swap(os.fsencode(sys.argv[1]), os.fsencode(sys.argv[2]), 2):  # RENAME_SWAP
    raise OSError(ctypes.get_errno(), 'Could not swap Yab applications')
PY
else
  mv "$next" "$APP"
fi
open "$APP"
echo "installed: $APP"
