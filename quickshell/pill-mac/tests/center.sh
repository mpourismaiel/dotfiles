#!/bin/sh
set -eu
. "$(dirname "$0")/lib.sh"
live 180
trap 'ending; hs -c "pill.show(\"idle\")"' EXIT
hs -c 'pill.show("idle")'
sleep .7
hs -c 'pill.centerProbe=nil;pill.view:evaluateJavaScript([=[
window.offsets=[];
function sampleSky(){
 const b=root.querySelector(".skyButton");
 if(b){
   const rect=b.getBoundingClientRect();
   offsets.push(Math.abs(rect.left+rect.width/2-innerWidth/2));
 }
 if(performance.now()-startTime<780)requestAnimationFrame(sampleSky);
}
window.startTime=performance.now();
requestAnimationFrame(sampleSky);
send("open","home");
]=])'
sleep 1
hs -c 'pill.view:evaluateJavaScript("[offsets.length,Math.max(...offsets)]",function(v) pill.centerProbe=v end)'
sleep .3
hs -c 'local r=pill.centerProbe;print("frames, max drift in points",r[1],r[2]);assert(r[1]>5 and r[2]<1)'
