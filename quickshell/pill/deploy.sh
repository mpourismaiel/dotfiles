#!/bin/sh
# deploy.sh — validate the pill sources (via ./check.sh), then copy them to the
# live Quickshell config at ~/.config/quickshell/pill/.
#
# USER-ONLY: this script touches the live config. AI agents must never run it —
# they validate with ./check.sh and leave deploying to the user.
#
# Nothing is copied until every check passes, and only changed files are copied
# (so the running shell reloads once, only when something actually changed).
#
# Usage: deploy.sh [--close]
#   --close  close the terminal after a successful deploy (used by the
#            __ignore__/scripts/ `SPC p S` wrapper; interactive runs omit it).
set -eu
cd "$(dirname "$0")"
DEST="$HOME/.config/quickshell/pill"

CLOSE=0
for arg in "$@"; do
    case "$arg" in
        --close) CLOSE=1 ;;
    esac
done

./check.sh

# --- Copy changed files to the live config ------------------------------------
# The shared web pages (../pill-ui) go to ~/.config/quickshell/pill-ui, beside it.
# Files that exist live but not here are left alone — just surfaced.
./copy-pill.sh "$DEST"
echo "done — the running pill reloads on its own when something changed"

# Close the terminal only when asked (the SPC p S wrapper passes --close); a
# failed deploy exits non-zero above, so we never reach this on failure.
if [ "$CLOSE" -eq 1 ]; then
    echo "closing terminal…"
    sleep 1
    kill -HUP "$PPID" 2>/dev/null || true
fi
