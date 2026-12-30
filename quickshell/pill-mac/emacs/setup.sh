#!/bin/sh
set -eu
# usage: sh emacs/setup.sh [Workspace ...] [Project:Workspace ...]
[ $# -gt 0 ] || set -- Personal Work
for arg in "$@"; do
  case "$arg" in ""|*[!A-Za-z0-9:_-]*|:*|*:) echo "Use letters, digits, - or _ in names: $arg" >&2; exit 1;; esac
done
dir="$HOME/.config/pill-emacs"
umask 077
mkdir -p "$dir" "$HOME/Org/Pill"
tmp=$(mktemp "$dir/package.XXXXXX")
trap 'rm -f "$tmp"' EXIT
curl -fsSL https://raw.githubusercontent.com/nex3/perspective-el/37437b339abfc23a37aa5803a09563ccdfab1f9a/perspective.el -o "$tmp"
echo "7d1f8467bcaeaea19dce1235ac65be50317b0c504c33bcfae301cd69b7367810  $tmp" | shasum -a 256 -c -
mv "$tmp" "$dir/perspective.el"
names= projects=
for arg in "$@"; do
  case "$arg" in
    *:*) projects="$projects (\"${arg%%:*}\" . \"${arg#*:}\")" ;;
    *) names="$names \"$arg\"" ;;
  esac
done
printf "(setq pill-names '(%s)\n      pill-projects '(%s))\n" "${names# }" "${projects# }" > "$dir/names.el"
for arg in "$@"; do
  name=${arg%%:*}
  file="$HOME/Org/Pill/$name.org"
  if [ ! -e "$file" ]; then (set -C; printf '#+title: %s\n\n' "$name" > "$file"); fi
done
