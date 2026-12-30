#!/bin/sh
# Live themes: switches the real Pill through every theme, plays each short show
# and checks that nothing throws and the scenery stops by itself. Takes about
# two minutes. Restores the theme, colours and layout.
# Usage: sh tests/themes.sh [folder for one picture of each show]
set -eu
. "$(dirname "$0")/lib.sh"
live 400
h() { hs -c "$1"; }
js() { h "pill.probe=nil;pill.view:evaluateJavaScript([=[$1]=],function(v,e) pill.probe=v or hs.inspect(e) end)" >/dev/null; sleep .4; h 'print(pill.probe)' | tail -1; }
[ "$(js 'String(!!journal.colors)')" = false ] || { echo "Reset your own colours first. Changing the theme clears them."; exit 1; }
h 'pill.kept={} for _,k in ipairs({"look","theme","layout","closed","layoutBefore"}) do pill.kept[k]=hs.settings.get("pill."..k) end'
restore() {
    ending
    js 'window.requestAnimationFrame=realFrame;window.onerror=null;1' >/dev/null
    js 'send("look","'"$(h 'print(pill.kept.look or "editorial")' | tail -1)"'");1' >/dev/null
    js 'send("layout","'"$(h 'print(pill.kept.layout or "capsules")' | tail -1)"'");1' >/dev/null
    js 'send("closedBar","'"$(h 'print(pill.kept.closed or pill.kept.layout or "capsules")' | tail -1)"'");1' >/dev/null
    js 'send("theme","'"$(h 'print(pill.kept.theme or "own")' | tail -1)"'");1' >/dev/null
    h 'if pill.kept.layoutBefore then hs.settings.set("pill.layoutBefore",pill.kept.layoutBefore) end;pill.kept=nil;pill.show("idle")' >/dev/null
}
trap restore EXIT
js 'window.frames0=0;window.realFrame=requestAnimationFrame;window.requestAnimationFrame=f=>{frames0++;return realFrame(f)};window.thrown=[];window.onerror=(m,f,l)=>{thrown.push(look+": "+m+" line "+l)};1' >/dev/null
bad=0
for look in $(js 'Object.keys(looks).join(" ")'); do
    js "look='$look';send('look','$look');1" >/dev/null
    h 'pill.show("clock")' >/dev/null; sleep .6
    got=$(js "String(document.documentElement.dataset.theme==='$look'&&root.className==='clock'&&root.querySelector('section').clientHeight>200&&[...document.querySelectorAll('canvas')].every(c=>root.contains(c)||c.id==='sceneNotch'||c.classList.contains('forged')||c.closest('.looks'))&&Scenes.play())")
    sleep 1.2
    [ -z "${1:-}" ] || h "local w=pill.view:hswindow();local i=w and w:snapshot();print(i and i:saveToFile('$1/$look.png'))" | tail -1 | grep -q true || echo "no picture of $look"
    cost=$(js '{const a=performance.now();for(let i=0;i<20;i++)Scenes.draw();((performance.now()-a)/20).toFixed(1)}')
    if [ "$got" = true ]; then echo "ok $look, $cost ms a frame"; else echo "FAIL $look: $got"; bad=1; fi
done
h 'pill.show("idle")' >/dev/null; sleep 1
js 'frames0=0;1' >/dev/null; sleep 2
[ "$(js 'String(frames0)')" = 0 ] && echo "ok nothing moves at rest" || { echo "FAIL scenery runs at rest"; bad=1; }
thrown=$(js 'thrown.join("; ")||"none"'); [ "$thrown" = none ] || { echo "FAIL errors: $thrown"; bad=1; }
[ $bad = 0 ] && echo "PASS live themes"
exit $bad
