#!/bin/bash
# Terminal launched from a .command file has no access to ~/Documents (macOS privacy),
# so the project is copied to a scratch folder in $HOME, built there, and the log copied back.
SRC="$(cd "$(dirname "$0")" && pwd)"
WORK="$HOME/gm_glasses_ble_build"
rm -rf "$WORK"; mkdir -p "$WORK"
cp -R "$SRC"/. "$WORK"/ 2>/dev/null
cd "$WORK" || exit 1
DART="${DART:-$(command -v dart || echo /opt/homebrew/bin/dart)}"
{
  echo "== $(date) =="
  "$DART" --version
  "$DART" pub get && "$DART" analyze; "$DART" test -r expanded; echo "== test exit $? =="
  "$DART" run example/main.dart
} > "$WORK/test_output.txt" 2>&1
cp "$WORK/test_output.txt" "$SRC/test_output.txt" 2>/dev/null || open "$WORK/test_output.txt"
