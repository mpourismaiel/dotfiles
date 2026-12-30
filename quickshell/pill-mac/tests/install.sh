#!/bin/sh
# Run with an isolated home. Never start or reload Hammerspoon here.
set -eu
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp/test home"
mkdir -p "$HOME"
test ! -f hammerspoon/local.lua || git check-ignore -q hammerspoon/local.lua
./install.sh
link="$HOME/.hammerspoon/init.lua"
test "$(readlink "$link")" = "$PWD/hammerspoon/init.lua"
./install.sh | grep -q "Already linked"
test "$(readlink "$link")" = "$PWD/hammerspoon/init.lua"
rm "$link"
echo existing > "$link"
if ./install.sh; then exit 1; fi
test "$(cat "$link")" = existing
echo 'PASS · clean install, existing symlink and existing config'
