#!/bin/sh
set -eu
. "$(dirname "$0")/lib.sh"
live 180
hs -c 'pill.origMouse=hs.mouse.absolutePosition();pill.origSpace=hs.spaces.focusedSpace();pill.module=[['"$PWD"'/hammerspoon/desktops.lua]]'
cleanup(){
 ending
 hs -c 'hs.mouse.absolutePosition(pill.origMouse);pill.show("idle");if hs.spaces.focusedSpace()~=pill.origSpace then dofile(pill.module)(hs)(pill.origSpace) end'
}
trap cleanup EXIT
click(){
 hs -c "pill.pos=nil;pill.view:evaluateJavaScript(\"(()=>{let r=root.querySelector('$1').getBoundingClientRect();return [r.x+r.width/2,r.y+r.height/2]})()\",function(r) pill.pos=r end);return nil" >/dev/null
 sleep .25
 hs -c 'local p=pill.pos;assert(p);local f=pill.view:frame();pill.clickTimer=hs.timer.doAfter(.08,function() hs.eventtap.leftClick({x=f.x+p[1],y=f.y+p[2]}) end)'
 sleep 1
}
home(){
 hs -c 'pill.show("home")'
 sleep .8
}
home
 for id in $(hs -c 'for _,v in ipairs(hs.spaces.spacesForScreen())do if v~=pill.origSpace then print(v)end end; print(pill.origSpace)');do
 hs -c "pill.targetSpace=$id"
 click "[data-action=space][data-value=\\\"$id\\\"]"
 sleep .6
 hs -c 'print("arrived",hs.spaces.focusedSpace());assert(hs.spaces.focusedSpace()==pill.targetSpace)'
 hs -c 'pill.indicator=nil;pill.view:evaluateJavaScript("Number(root.querySelector(\".home .space.current\")?.dataset.value)",function(v) pill.indicator=v end);return nil' >/dev/null
 sleep .2
 hs -c 'assert(pill.view:isVisible() and pill.view:frame().h==150);print("active dot",pill.indicator);assert(pill.indicator==pill.targetSpace)'
done
