#!/bin/sh
set -eu
. "$(dirname "$0")/lib.sh"
live 180
trap 'ending; hs -c "pill.show(\"idle\")"' EXIT
hs -c 'pill.show("tools")'
sleep .65
hs -c 'pill.view:evaluateJavaScript([=[
(()=>{
 const saved=journal,oldBoards=boards,oldIndex=boardIndex;boards=[[]];boardIndex=0;
 try {
  journal={};
  for(const name of tools){
    tool=name;render();
    if(!root.querySelector("section h2")||root.querySelector("section").scrollWidth>root.querySelector("section").clientWidth+1)return name;
  }
  if(!due({date:"2026-01-31",repeat:"Monthly"},"2026-02-28"))return "month";
  if(due({date:"2026-01-31",repeat:"Monthly"},"2026-03-30"))return "drift";
  if(!due({date:"2026-02-01",repeat:"Weekly"},"2026-02-08"))return "week";
  if(!fuzzy("code review","cdrv"))return "fuzzy";
  tool="Studio";render();storeBoard();studioAction("add");studioAction("prev");if(!boardCanvas||boardIndex!==0)return "board";
  reviewCapture(boardCanvas.toDataURL());if(boards.length!==3||boardIndex!==2)return "review";
  if(!validPalette(palettes.ember.slice(1))||validPalette(["#ffffff","#ffffff","#ffffff","#ffffff"]))return "contrast";
  if(!workingHours(new Date("2026-01-05T05:30:00Z"),"Asia/Dubai")||workingHours(new Date("2026-01-05T05:30:00Z"),"Europe/London"))return "zone";
  toolAction("tool","Devices");
  return "PASS";
 }finally{journal=saved;boards=oldBoards;boardIndex=oldIndex}
})()
]=],function(v,e)pill.toolTest=v or e end)'
sleep 1
hs -c 'print(hs.inspect(pill.toolTest));assert(pill.toolTest=="PASS");pill.view:evaluateJavaScript("utilityResult.Devices?.devices.length",function(v)pill.devices=v end)'
sleep .3
hs -c 'print(pill.devices);assert(pill.devices>0)'
