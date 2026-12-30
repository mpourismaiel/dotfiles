#!/bin/sh
# Exercise the registered shortcut on an unlocked Mac with Accessibility.
set -eu
. "$(dirname "$0")/lib.sh"
live 180
hs -c 'assert(hs.accessibilityState() and pill.toggle and pill.view:isVisible());pill.show("idle")'
toggle() {
    hs -c 'hs.eventtap.keyStroke({"ctrl","alt","cmd"},"p",10000)'
    sleep .6
}
trap 'ending; hs -c "pill.show(\"idle\")"' EXIT
toggle
hs -c 'pill.view:evaluateJavaScript("[root.className,root.querySelectorAll(\".space\").length,root.querySelectorAll(\".current\").length,root.scrollHeight<=innerHeight,root.querySelectorAll(\".app img\").length]",function(r) pill.dashboardTest=r end);return nil'
sleep .4
hs -c 'local r=pill.dashboardTest;print(hs.inspect(r));assert(r[1]=="home" and r[2]==math.min(12,#hs.spaces.spacesForScreen(hs.screen.primaryScreen())) and r[3]==1 and r[4] and r[5]==4)'
toggle
hs -c 'local f=pill.view:frame();local s=hs.screen.primaryScreen():fullFrame();assert(f.y==s.y and f.h<=38 and math.abs(f.x+f.w/2-s.x-s.w/2)<=1);print("Centered and collapsed")'
