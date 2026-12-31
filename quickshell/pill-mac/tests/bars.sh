#!/bin/sh
# Live bars: every open and closed bar in the real Pill. Hover opens it, leaving
# folds it, a page opens below it, and it stays clear of the camera. Keep the
# mouse still. Restores your bar and theme. Usage: sh tests/bars.sh [folder for pictures]
set -eu
. "$(dirname "$0")/lib.sh"
live 500
h() { hs -c "$1"; }
js() { h "pill.probe=nil;pill.view:evaluateJavaScript([=[$1]=],function(v,e) pill.probe=v or hs.inspect(e) end)" >/dev/null; sleep .4; h 'print(pill.probe)' | tail -1; }
page() { js 'data.page'; }
move() { h "local f=hs.screen.primaryScreen():fullFrame();local p={x=f.x+f.w/2+($1),y=f.y+($2)};hs.mouse.absolutePosition(p);hs.eventtap.event.newMouseEvent(hs.eventtap.event.types.mouseMoved,p):post()"; }
picture() { [ -z "$dir" ] || h "local w=pill.view:hswindow();local i=w and w:snapshot();print(i and i:saveToFile('$dir/$1.png'))" >/dev/null; }
dir=${1:-}; bad=0
want() { if [ "$2" = "$3" ]; then echo "ok $1"; else echo "FAIL $1: $2, wanted $3"; bad=1; fi; }
open=$(h 'print(hs.settings.get("pill.layout") or "capsules")' | tail -1); closed=$(h 'print(hs.settings.get("pill.closed") or "")' | tail -1)
before=$(h 'print(hs.settings.get("pill.layoutBefore") or "")' | tail -1); pinned=$(js 'String(!!data.pinned)')
[ "$pinned" = false ] || { echo "Unpin the bar first"; exit 1; }
look=$(h 'print(hs.settings.get("pill.look") or "editorial")' | tail -1); theme=$(h 'print(hs.settings.get("pill.theme") or "own")' | tail -1)
h 'pill.oldMouse=hs.mouse.absolutePosition()' >/dev/null
restore() {
    ending
    # The theme first: it brings its own bar and sets the colours back to its own.
    js "look='$look';send('look','$look');1" >/dev/null
    js "send('layout','$open');1" >/dev/null; js "send('closedBar','${closed:-$open}');1" >/dev/null
    js "send('theme','$theme');1" >/dev/null
    h "if '$before'~='' then hs.settings.set('pill.layoutBefore','$before') else hs.settings.clear('pill.layoutBefore') end;pill.show('idle');hs.mouse.absolutePosition(pill.oldMouse)" >/dev/null
}
trap restore EXIT
js 'window.thrown=[];window.onerror=(m,f,l)=>{thrown.push(data.bar+": "+m+" line "+l)};1' >/dev/null
for bar in original capsules satellites island line side beads fan sword lightblade racer koobideh slinger ink blackhole blast katana nichirin; do
    move 0 500
    js "send('layout','$bar');1" >/dev/null; h 'pill.show("idle")' >/dev/null; sleep .9
    want "$bar rests" "$(js 'data.page+" "+data.bar')" "idle $bar"; picture "$bar-closed"
    if [ "$bar" != original ]; then
        # The closed window takes no more room than the bar, so clicks beside it pass.
        want "$bar leaves room" "$(js 'String(Math.abs(innerWidth-data.dock.w)<2&&Math.abs(innerHeight-data.dock.h)<2)')" true
        move 110 3; [ "$bar" = fan ] && move 98 30; sleep 1; want "$bar opens on hover" "$(page)" home; picture "$bar-open"
        want "$bar clear of the camera" "$(js '{const f=dock.getBoundingClientRect(),c=data.dock.x??0,m=data.bar==="side"?f.left+data.dock.camera/2:innerWidth/2,w=data.dock.camera/2;String([...dock.querySelectorAll("button")].every(b=>{const r=b.getBoundingClientRect();return !r.width||r.top>=30||r.right<=m-w+1||r.left>=m+w-1}))}')" true
        move 0 700; sleep 1.4; want "$bar folds" "$(page)" idle
    fi
    h 'pill.show("tray")' >/dev/null; sleep .9
    want "$bar shows a page" "$(js 'String(data.page==="tray"&&root.getBoundingClientRect().top>=(data.dock?data.dock.h-1:0)&&root.getBoundingClientRect().bottom<=innerHeight+1&&root.getBoundingClientRect().left>=-1)')" true; picture "$bar-page"
done
for bar in lightblade racer koobideh slinger ink blackhole blast katana nichirin sword; do
    js "send('layout','capsules');1" >/dev/null; js "send('closedBar','$bar');1" >/dev/null
    move 0 500; h 'pill.show("idle")' >/dev/null; sleep 1.2
    want "$bar rests" "$(js 'data.page+" "+data.bar+" "+data.openBar')" "idle $bar capsules"; picture "$bar-closed"
    want "$bar leaves room" "$(js 'String(Math.abs(innerWidth-data.dock.w)<2&&Math.abs(innerHeight-data.dock.h)<2)')" true
    case $bar in slinger|ink|blackhole|sword) hangs=true;; *) hangs=false;; esac
    want "$bar hangs below" "$(h 'print(pill.hang.state().visible)' | tail -1)" $hangs
    move 110 3; sleep 1; want "$bar opens on hover" "$(js 'data.page+" "+data.bar')" "home capsules"
    want "$bar lets go" "$(h 'print(pill.hang.state().visible)' | tail -1)" false
done
# tests/bars.lua covers the rules for switching. This one walk shows the Pill follows them.
js "send('layout','capsules');1" >/dev/null; js "send('closedBar','island');1" >/dev/null; js "send('look','orbit');1" >/dev/null
js "send('look','ink');1" >/dev/null; js "send('openBar','koobideh');1" >/dev/null; js "send('look','orbit');1" >/dev/null
want "leaving a theme keeps the bar picked by hand" "$(js 'data.openBar+" "+data.closedBar')" "koobideh island"
js "send('closedBar','original');1" >/dev/null; js "send('layout','capsules');1" >/dev/null; js "send('closedBar','original');1" >/dev/null
move 0 500; h 'pill.show("idle")' >/dev/null; sleep .8
want "closed Original goes with open Capsules" "$(js 'data.bar+" "+data.openBar')" "original capsules"
move 120 10; sleep 1; want "and opens on hover" "$(js 'data.page+" "+data.bar')" "home capsules"
want "no errors" "$(js 'thrown.join("; ")||"none"')" none
[ $bad = 0 ] && echo "PASS live bars"
exit $bad
