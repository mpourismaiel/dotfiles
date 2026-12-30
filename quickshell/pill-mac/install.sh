#!/bin/sh
set -eu
dir="$HOME/.hammerspoon"
src="$(cd "$(dirname "$0")" && pwd)/hammerspoon/init.lua"
mkdir -p "$dir"
if [ "$(readlink "$dir/init.lua" 2>/dev/null)" = "$src" ]; then
  echo "Already linked to $src. Reload Hammerspoon to apply changes."
  exit 0
fi
if [ -e "$dir/init.lua" ] || [ -L "$dir/init.lua" ]; then
  echo "Keeping existing init.lua. See README for manual integration."
  exit 1
fi
ln -s "$src" "$dir/init.lua"
echo "Linked $src. Start Hammerspoon or reload its configuration."
