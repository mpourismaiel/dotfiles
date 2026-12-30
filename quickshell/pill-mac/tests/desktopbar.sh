#!/bin/sh
# Live deck: the handle, pointing at a desktop, switching to the current one
# and Escape. Restores the pointer. Keep the mouse still.
set -eu
. "$(dirname "$0")/lib.sh"
live 180
js() { hs -c "pill.probe=nil;pill.bottom.view:evaluateJavaScript([=[$1]=],function(v,e) pill.probe=v or hs.inspect(e) end)" >/dev/null; sleep .4; hs -c 'print(pill.probe)' | tail -1; }
want() { [ "$2" = "$3" ] || { echo "FAIL $1: $2, wanted $3"; exit 1; }; echo "ok $1"; }
hs -c 'pill.barMouse=hs.mouse.absolutePosition();pill.barSpace=hs.spaces.focusedSpace();pill.show("idle");pill.bottom.reset()'
trap 'ending; hs -c "pill.bottom.reset();hs.mouse.absolutePosition(pill.barMouse);pill.show(\"idle\")"' EXIT
sleep .7
want "one dot for each desktop" "$(js 'String(root.querySelectorAll(".handle i").length===model.desks.length&&root.querySelectorAll(".handle .now").length===1)')" true
hs -c 'local f=pill.bottom.view:frame();hs.eventtap.leftClick({x=f.x+f.w/2,y=f.y+f.h-9})'; sleep 1.6
want "the handle opens the deck" "$(hs -c 'print(pill.bottom.mode)' | tail -1)" deck
want "it shows this desktop" "$(js 'String(root.querySelector(".desk.now.shown")!=null&&root.querySelectorAll(".window").length===model.desks.find(d=>d.active).windows.length)')" true
want "every desktop has its apps" "$(js 'String(model.desks.every((d,i)=>root.querySelectorAll(".desk")[i].querySelectorAll("img").length===Math.min(4,list(d.icons).length)))')" true
want "a workspace shows tabs and mail" "$(js '{const d=model.desks.find(d=>d.account);if(d)show(d.id);String(!d||root.querySelectorAll(".columns section").length===3)}')" true
want "nothing is cut off" "$(js 'String(root.scrollWidth<=root.clientWidth+1&&root.scrollHeight<=root.clientHeight+1)')" true
js 'root.querySelector(".desk.now").click();1' >/dev/null; sleep 1
want "it stays open after a switch" "$(hs -c 'print(pill.bottom.mode,hs.spaces.focusedSpace()==pill.barSpace)' | tail -1 | tr '\t' ' ')" "deck true"
js 'document.onkeydown({key:"Escape"});1' >/dev/null; sleep .5
want "Escape closes it" "$(hs -c 'print(pill.bottom.mode)' | tail -1)" tab
echo "PASS live deck"
