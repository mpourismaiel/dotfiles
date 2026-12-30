#!/bin/sh
# Render the actual controls in WebKit with an isolated audio bridge.
set -eu
. "$(dirname "$0")/lib.sh"
live 180
hs -c 'pill.soundResult=nil;pill.show("home")'
trap 'ending; hs -c "pill.show(\"idle\")"' EXIT
sleep .75
hs -c 'pill.view:evaluateJavaScript([=[(() => {try {
  if(!data.capture) return "history disabled";
  const box=quickBox();
  let level=32,muted=false;
  const display=Function("requestQuick","quickBox","icon","paintVolume","const quickKey=\"sound\";let lastQuick;return "+quickStatus.toString())(
    (k,v)=>{if(v==="mute") muted=!muted;else level=v; display({kind:k,level,muted})},
    ()=>box,icon,paintVolume);
  display({kind:"sound",level,muted});
  const speaker=box.querySelector("#mute"), slider=box.querySelector("input");
  if(!speaker.querySelector("svg") || speaker.textContent) return "icon";
  speaker.click();
  if(!muted || speaker.title!=="Unmute") return "mute";
  speaker.click();
  if(muted || speaker.title!=="Mute") return "unmute";
  for(const value of [0,31,100]){
    slider.value=value;slider.dispatchEvent(new Event("input"));
    if(level!==value || slider.style.getPropertyValue("--level")!==value+"%")return "track";
  }
  return "PASS";}catch(e){return String(e)}
})()]=],function(r,e) pill.soundResult=r or hs.inspect(e) end)'
sleep .4
result=$(hs -c 'print(pill.soundResult)')
echo "$result"
[ "$result" = PASS ]
