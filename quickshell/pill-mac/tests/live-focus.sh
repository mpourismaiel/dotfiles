#!/bin/sh
set -eu
. "$(dirname "$0")/lib.sh"
live 180
hs -c 'assert(not pill.focus.state().kind);pill.show("inbox")'
trap 'ending; hs -c "pill.focus.set{kind=\"off\"};pill.show(\"idle\")"' EXIT
sleep .8
hs -c 'pill.view:evaluateJavaScript([=[for(const selector of ["[data-action=focusOpen]","[data-action=duration][data-value=\"50\"]","[data-action=focusSet][data-value=quiet]"])root.querySelector(selector).click();true]=],function(v,e)pill.focusClicks=v or e end)'
sleep .5
hs -c 'assert(pill.focusClicks==true and pill.focus.state().kind=="quiet" and pill.focus.state().ends>os.time()+2990);pill.show("idle")'
sleep .7
hs -c 'pill.notify("Quiet check","Local fixture","Pill","pill-focus-check");assert(not pill.focus.visible());pill.show("inbox")'
sleep .6
hs -c 'pill.view:evaluateJavaScript([=[(()=>{const a=alerts.find(x=>x.id==="pill-focus-check");if(!a)return false;root.querySelector("[data-action=focusSet][data-value=off]").click();return true})()]=],function(v)pill.quiet=v end)'
sleep .6
hs -c 'assert(pill.quiet and not pill.focus.state().kind);for i=1,16 do local k,a=debug.getupvalue(pill.notify,i);if k=="alerts" then for j=#a,1,-1 do if a[j].id=="pill-focus-check" then table.remove(a,j) end end end end;print("PASS live Focus buttons, duration, quiet delivery and End")'
