#!/bin/sh
# Every Theme on every page in headless Chrome. Needs no Hammerspoon.
# usage: sh tests/layout.sh            check for overflow, then contrast
#        sh tests/layout.sh contrast   only the contrast of words on the object themes
#        sh tests/layout.sh shot out.png "look=watch&page=tray" ...   SCALE=2 for sharper pictures
set -eu
cd "$(dirname "$0")/.."
export TZ=Europe/Lisbon # The pages name the city of the time zone, so pictures never show yours.
for chrome in "${CHROME:-}" $(ls -d "$HOME"/Library/Caches/ms-playwright/chromium_headless_shell-*/*/chrome-headless-shell 2>/dev/null || true) \
    google-chrome chromium "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"; do
    [ -n "$chrome" ] && command -v "$chrome" >/dev/null && break
done
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
gl=--disable-gpu; [ "$(uname)" = Darwin ] && gl=--use-angle=metal # the object themes need WebGL
node tests/layout/build.js "$tmp"
limit=$(command -v timeout >/dev/null && echo "timeout 900" || true) # Not part of macOS, where nothing has hung.
run() { $limit "$chrome" --headless --no-sandbox $gl --allow-file-access-from-files --hide-scrollbars --user-data-dir="$tmp/profile" "$@" 2>&1; }
if [ "${1:-}" = shot ]; then
    out=$2; shift 2
    query=$(node -e 'const u=process.argv.slice(1);console.log(u.map(x=>"u="+encodeURIComponent(x)).join("&")+" "+Math.ceil(u.length/2))' "$@")
    run --screenshot="$out" --force-device-scale-factor="${SCALE:-1}" --window-size="${WIDTH:-1932},$((${query##* } * (${HEIGHT:-500} + 21)))" --virtual-time-budget="${WAIT:-3000}" \
        "file://$tmp/sheet.html?h=${HEIGHT:-500}&${query% *}" | grep -E 'Uncaught|Error' | cut -c1-300 || true
    exit
fi
check() { # <page>
    log=$(run --timeout=240000 --virtual-time-budget=400000 --enable-logging=stderr --dump-dom "file://$tmp/$1.html" | grep -a CONSOLE | grep -avE 'GL Driver Message|fallback to software WebGL' | sed 's/.*CONSOLE[^"]*"//; s/", source.*//' || true)
    echo "$log" | grep -vE '^DONE .* bad 0$' | head -60 || true
    if echo "$log" | grep -q '^SKIPPED'; then return 0; fi
    echo "$log" | grep -E '^DONE' || { echo "FAIL: the $1 check did not finish"; return 1; }
    ! echo "$log" | grep -q '^Uncaught' && echo "$log" | grep -qE '^DONE .* bad 0$'
}
failed=0
[ "${1:-}" = contrast ] || check measure || failed=1
# Without a Mac's graphics, a software WebGL draws the materials. If that fails too, it prints SKIPPED.
[ "$(uname)" = Darwin ] || gl="--use-angle=swiftshader --enable-unsafe-swiftshader"
gl=${GL:-$gl}
check contrast || failed=1
exit $failed
