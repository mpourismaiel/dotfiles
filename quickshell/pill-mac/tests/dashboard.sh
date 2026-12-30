#!/bin/sh
# Run a live test with the Original bar, then restore the chosen bar.
# usage: sh tests/dashboard.sh tests/quick.sh
set -eu
. "$(dirname "$0")/lib.sh"
live 600
layout=$(hs -c 'print(hs.settings.get("pill.layout") or "capsules")' | tail -1)
closed=$(hs -c 'print(hs.settings.get("pill.closed") or "")' | tail -1)
set_layout() { hs -c "pill.view:evaluateJavaScript([[send('layout','$1')]])" >/dev/null; sleep 1; }
trap 'ending; set_layout "$layout"; hs -c "pill.view:evaluateJavaScript([[send(\"closedBar\",\"${closed:-$layout}\")]])" >/dev/null' EXIT
set_layout original
sh "$1"
