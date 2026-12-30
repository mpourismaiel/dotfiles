#!/bin/sh
# Native click test on an unlocked English-language Mac with Accessibility.
set -eu
. "$(dirname "$0")/lib.sh"
live 180
hs -c 'assert(hs.accessibilityState() and pill.view:isVisible());pill.previousApp=hs.application.frontmostApplication();pill.previousMouse=hs.mouse.absolutePosition()'
trap 'ending; hs -c "pill.show(\"idle\");hs.mouse.absolutePosition(pill.previousMouse);pill.previousApp:activate()"' EXIT
for name in battery sound; do
    hs -c 'pill.show("home")'
    sleep .8
    hs -c "pill.target=nil; pill.view:evaluateJavaScript(\"(()=>{const r=root.querySelector('[data-action=settings][data-value=$name]').getBoundingClientRect();return [r.x+r.width/2,r.y+r.height/2]})()\",function(r) pill.target=r end);return nil" >/dev/null
    sleep .2
    hs -c 'local f=pill.view:frame();assert(f.h==150 and pill.target);hs.eventtap.leftClick({x=f.x+pill.target[1],y=f.y+pill.target[2]})'
    sleep 2
    result=$(hs -c 'local a=hs.application.frontmostApplication();local w=a:mainWindow();print(a:bundleID().."/"..(w and w:title() or "").."/"..math.floor(pill.view:frame().h))')
    echo "$name -> $result"
    case "$name/$result" in
        battery/com.apple.systempreferences/Battery*/*|sound/com.apple.systempreferences/Sound/*) ;;
        *) exit 1 ;;
    esac
done
