#!/bin/sh
# Everything that runs without Hammerspoon or a Mac. Run it after any change.
set -eu
cd "$(dirname "$0")/.."
for file in ../pill-ui/*.js tests/*.js tests/layout/*.js; do node --check "$file"; done
node tests/bundle.js
for file in tests/*.sh install.sh app.sh; do sh -n "$file"; done
for file in tests/*.sh; do
    case "$file" in tests/lib.sh|tests/static.sh) continue;; esac
    # A test that calls hs without the helper can hang for good.
    if grep -qE '(^|[^[:alnum:]_.])hs -' "$file" && ! grep -q '/lib\.sh"$' "$file"; then
        echo "$file calls hs without tests/lib.sh"; exit 1
    fi
done
# A live test moves the pointer or opens pages, so it waits for a free Mac.
# seen.sh only looks.
for file in tests/*.sh; do
    case "${file#tests/}" in lib.sh|static.sh|layout.sh|install.sh|integration.sh|yield.sh|seen.sh) continue;; esac
    grep -qE '^live [0-9]+$' "$file" || { echo "$file does not call live from tests/lib.sh"; exit 1; }
    # Without this a person coming back during the restore would cut it short.
    if grep -qE '^trap ' "$file" && ! grep -qE "^trap 'ending; |^ +ending$" "$file"; then echo "$file has a restore that does not start with ending"; exit 1; fi
done
for file in tests/*; do
    [ -f "$file" ] || continue
    grep -qF "$(basename "$file")" tests/README.md || { echo "$file is missing from tests/README.md"; exit 1; }
done
# Hammerspoon runs Lua 5.4. Homebrew keeps that version out of PATH.
skipped=
for luac in luac5.4 /opt/homebrew/opt/lua@5.4/bin/luac /usr/local/opt/lua@5.4/bin/luac luac ''; do
    [ -n "$luac" ] && command -v "$luac" >/dev/null && break
done
if [ -n "$luac" ]; then for file in hammerspoon/*.lua tests/*.lua; do "$luac" -p "$file"; done
else skipped=", but SKIPPED Lua syntax: brew install lua@5.4"; fi
lua=$(printf %s "$luac" | sed 's/luac/lua/')
if [ -n "$luac" ]; then "$lua" tests/reminders.lua; "$lua" tests/usage.lua; "$lua" tests/habits.lua; "$lua" tests/suggest.lua; "$lua" tests/connect.lua; "$lua" tests/visible.lua; "$lua" tests/bars.lua; "$lua" tests/geometry.lua; LUA="$lua" sh tests/yield.sh; fi
python3 -B tests/activity.py
python3 -B tests/usage_report.py
python3 -B tests/suggestions.py
for name in untrusted suggest sky launcher agenda links; do node "tests/$name.js"; done
sh tests/install.sh
echo "PASS static checks$skipped"
