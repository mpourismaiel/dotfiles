#!/bin/sh
set -eu
. "$(dirname "$0")/lib.sh"
hs -c "pill.integrationStart=hs.timer.doAfter(.5,function() dofile([[$PWD/tests/integration.lua]]) end)"
sleep 42
for i in $(seq 1 90); do
    sleep 1
    status=$(hs -c 'local r=pill.integration;if r.done then print(r.count,r.git,table.concat(r.errors," | ")) end')
    if [ -n "$status" ]; then
        echo "$status"
        hs -c 'print(#pill.integration.errors)' | grep -qx 0
        exit
    fi
done
echo "FAIL: no result in time" >&2; exit 1
