#!/bin/sh
# The full check on a Mac with the Pill running. Keep the mouse still.
set -eu
. "$(dirname "$0")/lib.sh"
live 300
cd "$(dirname "$0")/.."
sh tests/static.sh
sh tests/layout.sh
if [ -f hammerspoon/private/test.py ]; then python3 -B hammerspoon/private/test.py; fi
# The page check runs on inside Hammerspoon, so an early stop has to end it.
trap 'ending; hs -c "pill.result=[[stopped]];pill.show([[idle]])" >/dev/null' EXIT
for name in clips windows accounts focus shelf utilities webmail smoke; do hs -c "dofile([[$PWD/tests/$name.lua]])"; done
for attempt in $(seq 1 22); do
    sleep 1
    result=$(hs -c 'return pill.result')
    [ "$result" = "running" ] || break
done
echo "$result"
[ "$result" = "PASS" ]
