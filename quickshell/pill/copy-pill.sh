#!/bin/sh
# copy-pill.sh — copy the pill, and the shared pages next to it, to a config folder.
#
# The part that deploy.sh and install.sh have in common. It copies only to the folder
# it is given and touches nothing else, so the tests use it with a temporary one.
# ../pill-ui lands beside the pill, where webhost.py looks for it.
#
# usage: copy-pill.sh <folder, like ~/.config/quickshell/pill> [--no-shortcuts]
set -eu
skip=; [ "${2:-}" = --no-shortcuts ] && skip=kde-shortcuts.kksrc
[ $# -ge 1 ] && [ -n "$1" ] || { sed -n 's/^# usage: /usage: /p' "$0" >&2; exit 2; }
cd "$(dirname "$0")"
dest=$1 ui=$(dirname "$1")/pill-ui
mkdir -p "$dest"
copied=0

# Replace by renaming, so the running pill never reads half a file.
put() {
    cmp -s "$1" "$2" && return 0
    cp -p "$1" "$2.new" && mv -f "$2.new" "$2"
    echo "copied: ${3:-$1}"
    copied=$((copied + 1))
}

for f in ../pill-ui/* ../pill-ui/*/*; do
    [ -f "$f" ] || continue
    case "$f" in */README.md) continue ;; esac
    name=${f#../pill-ui/}
    mkdir -p "$(dirname "$ui/$name")"
    put "$f" "$ui/$name" "pill-ui/$name"
done
# The pages first: the pill reloads by itself as soon as its own files change.
for f in *; do
    case "$f" in deploy.sh | install.sh | copy-pill.sh | check.sh | README.md | CLAUDE.md | INSTALL.md | "$skip") continue ;; esac
    [ -f "$f" ] || continue
    put "$f" "$dest/$f"
done
for f in "$dest"/*; do
    b=$(basename "$f")
    [ -e "$b" ] || echo "note: $b is in $dest but not in the repo"
done
echo "$copied file(s) copied"
