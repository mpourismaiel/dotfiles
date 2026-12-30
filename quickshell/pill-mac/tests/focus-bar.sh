#!/bin/sh
set -eu
. "$(dirname "$0")/lib.sh"
live 180
hs -c 'assert(not pill.focus.state().kind);pill.show("home");pill.barFocusTest=nil'
trap 'ending; hs -c "pill.focus.set{kind=\"off\"};pill.show(\"idle\")"' EXIT
sleep .7
hs -c 'pill.view:evaluateJavaScript([=[
(()=>{
 const moon=root.querySelector("nav [data-action=barFocus]");
 if(moon.nextElementSibling.dataset.action!=="presentation")return "order";
 moon.click();
 root.querySelector("[data-action=duration][data-value=\"50\"]").click();
 const f=root.querySelector(".focusBar");
 if(f.scrollWidth>f.clientWidth+1||f.getBoundingClientRect().bottom>root.getBoundingClientRect().bottom)return "overflow";
 root.querySelector("[data-action=focusSet][data-value=quiet]").click();
 return true;
})()
]=],function(v,e)pill.barFocusTest=v or e end)'
sleep .5
hs -c 'print(hs.inspect(pill.barFocusTest));assert(pill.barFocusTest==true and pill.focus.state().kind=="quiet" and pill.focus.state().ends>os.time()+2990);pill.view:evaluateJavaScript([=[root.querySelector("nav [data-action=barFocus].active").click();root.querySelector("footer [data-value=off]").click()]=])'
sleep .5
hs -c 'assert(not pill.focus.state().kind);print("PASS Focus position, fit, 50 min Quiet and End")'
