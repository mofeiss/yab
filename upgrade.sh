#!/bin/bash
# Builds this checkout as the browser that ships and puts it where that app
# lives, /Applications/yab.app, so what you change here is the browser you
# use: same folder, same cookies, same settings (build.sh's
# YAB_SHIPPING_IDENTITY).
#
#   ./upgrade.sh          build, replace /Applications/yab.app, open it
#
# The browser is quit first: one app with its id runs at a time, and the
# file it runs from is replaced.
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

YAB_SHIPPING_IDENTITY=1 ./build.sh

# The build is whole, and is the app that ships rather than the one beside
# it, before what is installed is touched.
test -x "$BUILT/Contents/MacOS/yab"
test "$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$BUILT/Contents/Info.plist")" = "$BUNDLE" \
  || { echo "$BUILT is not $BUNDLE: nothing installed" >&2; exit 1; }
rm -rf "$APP"
ditto "$BUILT" "$APP"
open "$APP"
echo "installed: $APP"
