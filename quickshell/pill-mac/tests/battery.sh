#!/bin/sh
# Exercise the real gauge in WebKit without changing any energy settings.
set -eu
. "$(dirname "$0")/lib.sh"
live 180
trap 'ending; hs -c "pill.show(\"idle\")"' EXIT
hs -c 'assert(pill.batteryWatcher);pill.show("tray")'
sleep .8
hs -c 'pill.gauge=nil;pill.view:evaluateJavaScript([=[
(()=>{
 const actual=data.battery, btn=root.querySelector("[data-value=battery]");
 const fill=btn.querySelector(".charge"), bolt=btn.querySelector(".bolt");
 const width=()=>fill.getBBox().width;
 const live=width();
 const expect=(v)=>Math.abs(width()-v)<.01;
 fill.style.transition="none";
 try{
   for(const p of [0,1,19,25,50,66.5,99,100,110]){
     paintBattery({level:p,charging:false});
     if(!expect(Math.min(p,100)*.18)||bolt.style.display!=="none")return "level "+p;
   }
   paintBattery({level:42,charging:true});
   if(!expect(7.56)||bolt.style.display==="none"||btn.dataset.power!=="charging"||!btn.title.includes("Charging"))return "charging";
   paintBattery({level:61,charging:false,source:"AC Power",draining:true});
   if(!btn.title.includes("Plugged in, still draining")||bolt.style.display==="none"||btn.dataset.power!=="plugged")return "draining";
   paintBattery({level:61,charging:false,source:"AC Power"});
   if(!btn.title.includes("Plugged in, not charging"))return "plugged";
   paintBattery({level:100,charging:false,full:true,source:"AC Power"});
   if(!btn.title.includes("Charged")||bolt.style.display!=="none")return "charged";
   paintBattery({level:50,charging:false,source:"Battery Power"});
   if(btn.title.includes("Plugged")||bolt.style.display!=="none")return "battery";
   paintBattery({});
   if(!expect(0)||!btn.title.includes("Unavailable"))return "unknown";
   return [live,actual.level,btn.dataset.action];
 }finally{paintBattery(actual);fill.style.transition=""}
})()
]=],function(v,e)pill.gauge=v or e end)'
sleep .4
hs -c 'local r=pill.gauge;print(hs.inspect(r));assert(type(r)=="table" and r[3]=="settings");assert(math.abs(r[1]-.18*hs.battery.percentage())<.01)'
