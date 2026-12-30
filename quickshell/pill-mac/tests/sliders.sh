#!/bin/sh
# Exercise the live WebKit controls without sending sound or display changes.
set -eu
. "$(dirname "$0")/lib.sh"
live 180
hs -c 'pill.sliders=nil;pill.view:evaluateJavaScript([=[
(()=>{
 if(data.page!=="idle"||data.private)return "Collapse the Pill and disable privacy first";
 const old={data,tool,clockOffset,weight,previewHour,quickKey,lastQuick,devices:utilityResult.Devices};
 const tested=[];
 try{
  const check=(selector,values,expected)=>{
   const el=root.querySelector(selector);
   if(!el||getComputedStyle(el).height!=="28px")throw Error(selector+" layout");
   for(let i=0;i<values.length;i++){
    el.value=values[i];
    if(el.id==="brightness"||el.id==="offset"||el.id==="weight"||el.matches(".scrub input"))
     el.dispatchEvent(new Event("input",{bubbles:true}));
    else paintVolume(el);
    const actual=parseFloat(el.style.getPropertyValue("--level"));
    if(!(Math.abs(actual-expected[i])<.05))throw Error(selector+" "+actual);
   }
   tested.push(selector);
  };
  data={...data,page:"tools"};
  utilityResult.Devices={devices:[],brightness:.41};
  tool="Devices";render();
  if(root.querySelector("#brightness").style.getPropertyValue("--level")!=="41%")return "initial display";
  check("#brightness",[0,29,100],[0,29,100]);
  tool="Clocks";render();check("#offset",[-1440,0,1440],[0,50,100]);
  tool="Studio";render();check("#weight",[1,13,25],[0,50,100]);
  data.page="weather";render();check(".scrub input",[0,12,23.99],[0,50,100]);
  data.page="home";render();quickKey="sound";quickStatus({kind:"sound",level:30});
  check("#quick input",[0,50,100],[0,50,100]);
  return tested;
 }catch(e){return String(e)}
 finally{
  ({data,tool,clockOffset,weight,previewHour,quickKey,lastQuick}=old);
  utilityResult.Devices=old.devices;paint();render();
 }
})()
]=],function(v,e)pill.sliders=v or e end)'
sleep .7
hs -c 'print(hs.inspect(pill.sliders));assert(type(pill.sliders)=="table" and #pill.sliders==5)'
