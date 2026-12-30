#!/bin/sh
set -eu
. "$(dirname "$0")/lib.sh"
live 180
original=$(emacsclient -s pill -e '(persp-current-name)'|tr -d '"')
last=$(emacsclient -s pill -e '(car (last pill-names))'|tr -d '"')
count=$(emacsclient -s pill -e '(length pill-names)')
hs -c 'pill.previousApp=hs.application.frontmostApplication();pill.show("idle")'
restore(){
  ending
  emacsclient -s pill -e "(persp-switch \"$original\")" >/dev/null
  hs -c 'pill.bottom.reset();pill.show("idle");pill.previousApp:activate()'
}
trap restore EXIT
bar(){
  hs -c "pill.bottom.view:evaluateJavaScript([[$1]])"
  sleep 1.2
}
bar 'send("bar")'
bar 'root.querySelector("button").click()'
hs -c 'assert(pill.bottom.mode=="editor")'
bar 'root.querySelectorAll("button")['"$count"'].dispatchEvent(new MouseEvent("contextmenu"))'
hs -c 'assert(pill.bottom.mode=="buffers")'
bar 'Array.from(root.querySelectorAll(".item")).find(b=>b.textContent==="'"$last"'.org").click()'
emacsclient -s pill -e '(list (persp-current-name) (buffer-name (window-buffer (selected-window))))'
emacsclient -s pill -e "(and (equal (persp-current-name) \"$last\") (equal (buffer-name (window-buffer (selected-window))) \"$last.org\"))"|grep -qx t
hs -c 'pill.show("agenda")'
sleep 1
hs -c 'pill.view:evaluateJavaScript("data.orgEnabled && !orgFailed && root.querySelectorAll(\".row [data-action=orgAdd]\").length===list(data.orgEnabled.workspaces).length",function(ok)pill.orgTest=ok end)'
sleep .4
hs -c 'assert(pill.orgTest);print("PASS Emacs bar, buffer selection and Org agenda")'
