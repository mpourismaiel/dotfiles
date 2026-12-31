#!/bin/sh
# copy-pill.sh — copy the pill, and the shared pages next to it, to a config folder.
#
# The part that deploy.sh and install.sh have in common. It copies only to the folder
# it is given and touches nothing else, so the tests use it with a temporary one.
# ../pill-ui lands beside the pill, where webhost.py looks for it.
#
# It stops with an error at the first file it can't copy, and before it copies anything
# when a shared page is missing. A file is replaced as a whole or not at all.
#
# usage: copy-pill.sh <folder, like ~/.config/quickshell/pill> [--no-shortcuts]
set -eu
skip=; [ "${2:-}" = --no-shortcuts ] && skip=kde-shortcuts.kksrc
[ $# -ge 1 ] && [ -n "$1" ] || { sed -n 's/^# usage: /usage: /p' "$0" >&2; exit 2; }
case "$1" in /*) dest=$1 ;; *) dest=$PWD/$1 ;; esac
ui=$(dirname "$dest")/pill-ui
cd "$(dirname "$0")"
copied=0 temp=

fail() { echo "copy-pill.sh: $*" >&2; exit 1; }

# The loader of the web pill reads the manifest and every page, style and font it names.
python3 -B -c 'import webui; webui.Ui().page("editorial", "check")' && [ -f ../pill-ui/LICENSE ] ||
    fail "the shared pages in ../pill-ui are not complete, nothing was copied"

# Only the temporary file of this run, also after a failure or Ctrl+C.
trap '[ -z "$temp" ] || rm -f -- "$temp"' EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM

# Replace by renaming, so the running pill never reads half a file. The checks are
# written out: set -e ignores a failure on the left of &&.
put() {
    cmp -s "$1" "$2" && return 0
    temp=$(mktemp "$(dirname "$2")/.copy-pill.XXXXXX") || fail "can't write in $(dirname "$2")"
    cp -p "$1" "$temp" || fail "can't copy ${3:-$1}, $2 was not changed"
    mv -fT "$temp" "$2" || fail "can't write $2, it was not changed"
    temp=
    echo "copied: ${3:-$1}"
    copied=$((copied + 1))
}

mkdir -p "$dest"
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
