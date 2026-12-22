#!/bin/bash
# Synthetic paths only. Neither invocation may launch Firefox.
set -eu
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -r "$tmp"' EXIT
app="$tmp/Test Browser.app"
profile="$tmp/Test Profile"
mkdir -p "$app/Contents/MacOS" "$profile"
touch "$app/Contents/MacOS/firefox"
chmod +x "$app/Contents/MacOS/firefox"
swiftc bin/launch-macos.swift -o "$tmp/launch"
if "$tmp/launch" --dry-run "$app" "$profile"; then exit 1; fi
touch "$profile/prefs.js"
"$tmp/launch" --dry-run "$app" "$profile" | grep -F '"--args", "-no-remote", "-profile", "'
# A stale lock file must not cause another Firefox instance to be activated.
touch "$profile/.parentlock"
"$tmp/launch" --dry-run "$app" "$profile" | grep -F '/Test Profile"'
# A different process holding the file open must not trigger a new launch.
exec 3<"$profile/.parentlock"
if "$tmp/launch" --dry-run "$app" "$profile" >"$tmp/result" 2>&1; then exit 1; fi
grep -F 'profile lock is open in another process' "$tmp/result"
exec 3<&-
