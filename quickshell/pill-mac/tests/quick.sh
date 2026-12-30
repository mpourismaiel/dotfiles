#!/bin/sh
# Use an isolated click target. Never toggle Bluetooth or write to the clipboard.
set -eu
. "$(dirname "$0")/lib.sh"
live 180
hs -c 'assert(pill.outside:isEnabled());pill.oldMouse=hs.mouse.absolutePosition();pill.show("home")'
trap 'ending; hs -c "if pill.targetCanvas then pill.targetCanvas:delete();pill.targetCanvas=nil end;hs.mouse.absolutePosition(pill.oldMouse);pill.show(\"idle\")"' EXIT
sleep 1
for icon in wifi bluetooth battery sound; do
  hs -c "pill.view:evaluateJavaScript(\"(()=>{const r=root.querySelector('[data-value=$icon]').getBoundingClientRect();return [r.x+15,r.y+15]})()\",function(p) local f=pill.view:frame();hs.mouse.absolutePosition({x=f.x+p[1],y=f.y+p[2]});hs.eventtap.event.newMouseEvent(hs.eventtap.event.types.mouseMoved,{x=f.x+p[1],y=f.y+p[2]}):post() end);return nil" >/dev/null
  sleep 1.2
  hs -c 'pill.quickTest=nil;pill.view:evaluateJavaScript("[quickKey,!!lastQuick,quickBox().scrollWidth<=quickBox().clientWidth+1,!!quickBox().querySelector(\"input\"),!!quickBox().querySelector(\"button\")]",function(r) pill.quickTest=r end);return nil' >/dev/null
  sleep .2
  hs -c "local r=pill.quickTest;print(hs.inspect(r));assert(r[1]=='$icon' and r[2] and r[3] and (r[1]~='sound' or r[4]))"
done
hs -c 'local f=pill.view:frame();for x=570,200,-10 do hs.eventtap.event.newMouseEvent(hs.eventtap.event.types.mouseMoved,{x=f.x+x,y=f.y+120}):post() end'
sleep .5
hs -c 'pill.view:evaluateJavaScript("quickKey",function(r) pill.hoverCheck=r end);return nil' >/dev/null
sleep .2
hs -c 'assert(pill.hoverCheck=="sound");pill.gotClick=false;local c=hs.canvas.new({x=120,y=260,w=70,h=70});pill.targetCanvas=c;c[1]={type="rectangle",action="fill",fillColor={white=.3},trackMouseDown=true};c:mouseCallback(function(_,m) if m=="mouseDown" then pill.gotClick=true end end);c:show()'
sleep .3
hs -c 'pill.clickTest=hs.timer.doAfter(.1,function() hs.eventtap.leftClick({x=150,y=290}) end)'
sleep 1
hs -c 'print(pill.gotClick,pill.view:frame().h);assert(pill.gotClick and pill.view:frame().h<=38)'
