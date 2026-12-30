#!/bin/sh
set -eu
. "$(dirname "$0")/lib.sh"
live 180
trap 'ending; hs -c "pill.show(\"idle\")"' EXIT
hs -c 'pill.dashboardCheck=nil;pill.show("home")'
sleep .8
hs -c 'pill.view:evaluateJavaScript([=[
(()=>{
 const icons=[...root.querySelectorAll(".app img")];
 return [icons.length,icons.every(i=>i.naturalWidth>0),data.apps.join(" / "),root.querySelector("nav").scrollWidth<=root.querySelector("nav").clientWidth+1];
})()
]=],function(v,e)pill.dashboardCheck=v or e end)'
sleep .4
hs -c 'local r=pill.dashboardCheck;print(hs.inspect(r));assert(r[1]==4 and r[2] and r[4])'
