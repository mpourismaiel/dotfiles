#!/bin/sh
# Live capsules: hover, click, outside click, change strip, alerts and launcher
# keys. Keep the mouse and keyboard still. Restores the pointer and front app.
set -eu
. "$(dirname "$0")/lib.sh"
live 180
h() { hs -c "$1"; }
page() { h 'for i=1,40 do local k,v=debug.getupvalue(pill.show,i);if k=="page" then print(v) end end' | tail -1; }
is() { got=$(page); [ "$got" = "$1" ] || { echo "FAIL $2: $got"; exit 1; }; echo "ok $2"; }
move() { h "local f=pill.view:frame();local p={x=f.x+f.w/2+($1),y=f.y+($2)};hs.mouse.absolutePosition(p);hs.eventtap.event.newMouseEvent(hs.eventtap.event.types.mouseMoved,p):post()"; }
key() { h "hs.eventtap.keyStroke({},'$1',20000)"; }
js() { h "pill.probe=nil;pill.view:evaluateJavaScript([=[$1]=],function(v,e) pill.probe=v or hs.inspect(e) end)" >/dev/null; sleep .7; h 'print(pill.probe)' | tail -1; }
[ "$(h 'print(hs.settings.get("pill.layout") or "capsules")' | tail -1)" = capsules ] || { echo "Choose the Capsules layout first"; exit 1; }
h 'pill.oldMouse=hs.mouse.absolutePosition();pill.oldApp=hs.application.frontmostApplication();pill.show("idle")'
trap 'ending; h "pill.focus.close();pill.show(\"idle\");hs.mouse.absolutePosition(pill.oldMouse);if pill.oldApp then pill.oldApp:activate() end"' EXIT
sleep .8
move 0 400; sleep .3
move -130 14; sleep .9; is home "hover opens"
move 0 400; sleep 1.2; is idle "leaving folds"
move -130 14; sleep .9; is home "hover opens again"
at=$(js '{const r=dock.querySelector("[data-value=tray]").getBoundingClientRect();String(Math.round(r.left+r.width/2-innerWidth/2))}')
h "local f=pill.view:frame();hs.eventtap.leftClick({x=f.x+f.w/2+($at),y=f.y+16})"; sleep .9; is tray "click opens Tray"
[ "$(js 'String([...dock.querySelectorAll(".capsule")].every(e=>{const r=e.getBoundingClientRect(),c=innerWidth/2,w=data.dock.camera/2;return r.right<=c-w+1||r.left>=c+w-1}))')" = true ]; echo "ok camera stays clear"
h 'local c=hs.canvas.new({x=110,y=500,w=90,h=90});pill.targetCanvas=c;pill.gotClick=false;c[1]={type="rectangle",action="fill",fillColor={white=.3},trackMouseDown=true};c:mouseCallback(function(_,m) if m=="mouseDown" then pill.gotClick=true end end);c:level(hs.canvas.windowLevels.status);c:show()'; sleep .4
h 'hs.eventtap.leftClick({x=150,y=540})'; sleep .9
h 'pill.targetCanvas:delete();pill.targetCanvas=nil;assert(pill.gotClick,"click was swallowed")'; is idle "outside click closes and passes through"
h 'for i,k in ipairs({"volume","brightness","keyboard","power"}) do pill.overlay.change({kind=k,level=i<3 and 40 or nil,text="Test"}) end'; sleep .5
h 'pill.overlay.view:evaluateJavaScript("strip.querySelectorAll(\".change:not(.going)\").length",function(v) pill.probe=v end)'; sleep .3
h 'assert(pill.overlay.visible() and pill.probe==3,"strip "..tostring(pill.probe))'; echo "ok change strip shows three"
sleep 2.2; h 'assert(not pill.overlay.visible(),"strip stayed")'; echo "ok change strip leaves"
for i in 1 2 3 4; do h "pill.overlay.alert({app='Pill',title='Test $i',text='Stack check'})"; done; sleep .6
h 'pill.overlay.view:evaluateJavaScript("alerts.querySelectorAll(\".alert:not(.going)\").length",function(v) pill.probe=v end)'; sleep .3
h 'assert(pill.probe==3,"alerts "..tostring(pill.probe));pill.overlay.close()'; echo "ok alerts stack to three"
h 'hs.application.get("com.apple.finder"):activate()'; sleep .8
h 'hs.eventtap.keyStroke({"ctrl","alt","cmd"},"space",20000)'; sleep 1.2; is launcher "shortcut opens the launcher"
[ "$(js 'String(launchApps.length>5&&document.activeElement.id==="launchQuery"&&document.hasFocus())')" = true ]; echo "ok launcher has the keyboard"
h 'hs.eventtap.keyStrokes("6*7")'; sleep .5
[ "$(js 'root.querySelector("#launchRows .picked span").textContent')" = 42 ]; echo "ok typing a sum"
key escape; sleep .3; key escape; sleep .8; is idle "Escape closes"
h 'local a=hs.application.frontmostApplication();assert(a:bundleID()=="com.apple.finder","focus went to "..a:name())'; echo "ok focus returns"
if [ "$(hs -c 'print(pill.clipboardKey~=nil)' | tail -1)" = true ]; then
    h 'hs.eventtap.keyStroke({"cmd","shift"},"v",20000)'; sleep 1.2; is clipboard "shortcut opens the clipboard"
    h 'hs.eventtap.keyStrokes("zq")'; sleep .5
    [ "$(js 'root.querySelector("#search").value')" = zq ]; echo "ok clipboard search has the keyboard"
    h 'hs.eventtap.keyStroke({"cmd","shift"},"v",20000)'; sleep .8; is idle "shortcut closes the clipboard"
    h 'local a=hs.application.frontmostApplication();assert(a:bundleID()=="com.apple.finder","focus went to "..a:name())'; echo "ok focus returns"
fi
echo "PASS live capsules"
