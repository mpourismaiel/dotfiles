#!/bin/sh
set -eu
umask 077
cd "$(dirname "$0")"
dir="$HOME/.config/pill-emacs/mahdi"
mkdir -p "$dir"
tmp=$(mktemp "$dir/file.XXXXXX")
trap 'rm -f "$tmp"' EXIT
fetch() {
  curl -fsSL "https://raw.githubusercontent.com/mpourismaiel/dotfiles/7c68fec4ff0d7e548537a8e4d357a3fc54701314/emacs/$1" -o "$tmp"
  echo "$2  $tmp" | shasum -a 256 -c -
  mv "$tmp" "$dir/${1##*/}"
}
fetch lisp/mp-workspaces.el 2e17ecb39e8fc4f72d73d1ddcb2f60c34e3d8dc35ba36a7fc7c4feef38b6635b
fetch packages/super-menu/super-menu.el bd87ba1b4028c19e9463205ebd86f78ae6d25888badfc7e344e6053db5e38a1b
fetch packages/workspace-hud/workspace-hud.el a13763385761aaecb5e8452463165ac917a154f73721aa154be803bdb10b6942
fetch packages/svg-header/svg-header.el 868c030dfa1cddd6d713682129f3bb5a1754da8b09c9c7a6d1045d437dfc932a
emacs -Q --batch -l packages.el
