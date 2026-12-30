#!/bin/sh
set -eu
. "$(dirname "$0")/lib.sh"
live 180
hs -c 'assert(pill.view:isVisible() and pill.view:frame().h<=38);pill.startMouse=hs.mouse.absolutePosition();pill.startApp=hs.application.frontmostApplication()'
trap 'ending; hs -c "pill.show(\"idle\");hs.mouse.absolutePosition(pill.startMouse);pill.startApp:activate()"' EXIT
click(){
    hs -c "local f=pill.view:frame();pill.probeClick=hs.timer.doAfter(.1,function() hs.eventtap.leftClick({x=f.x+f.w/2+($1),y=f.y+$2}) end)"
    sleep .85
}
verify(){
    hs -c 'pill.probeResult=nil;pill.view:evaluateJavaScript("[root.className,innerHeight,!!root.querySelector(\"#search\")]",function(r) pill.probeResult=r end);return nil' >/dev/null
    sleep .2
    hs -c "local r=pill.probeResult;print(hs.inspect(r));assert(r[1]=='$1')"
}
click -138 16
verify home
click 242 120
verify clipboard
hs -c 'assert(pill.probeResult[3]);pill.show("idle")'
sleep .8
click 138 16
verify home
