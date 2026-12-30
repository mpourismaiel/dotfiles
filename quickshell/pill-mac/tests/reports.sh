#!/bin/sh
set -eu
. "$(dirname "$0")/lib.sh"
live 300
trap 'ending; hs -c "pill.show(\"idle\")"' EXIT
hs -c 'pill.show("done")'
for scope in All ${WORKSPACES:-Personal Work};do
 hs -c "pill.view:evaluateJavaScript([=[document.querySelector('[data-action=scope][data-value=$scope]').click()]=])"
 for i in $(seq 1 50);do
  sleep .4
  hs -c 'pill.view:evaluateJavaScript([[root.querySelector("#code h2")?.textContent||"wait"]],function(r)pill.gitTest=r end)'
  sleep .2
  result=$(hs -c 'return pill.gitTest')
  case "$result" in *commit*) break;; esac
 done
 echo "$scope $result"
 echo "$result"|grep -q commit
done
