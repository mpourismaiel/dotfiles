// Sample cards for the layout tool: "alerts=all&look=orbit&colors=...&light=1".
const Q=new URLSearchParams(location.search),T=Date.now()/1000;
document.documentElement.style.background="#7d8894";
setLook({look:Q.get("look")||"editorial",colors:Q.get("colors")?.split(","),light:!!Q.get("light")});
addAlert({kind:"tasks",title:"4 tasks for today",tasks:[{index:1,title:"Call the bank"},{index:2,title:"Send the signed contract back to the housing office"},{index:3,title:"Renew passport",since:"since 24 Dec"}],more:1,stay:99});
addAlert({kind:"meeting",title:"Product design sync",text:"14:00 – 14:30 · Work",button:"Join",start:T+(+Q.get("in")||221),lead:300,stay:99});
addAlert({app:"Emacs",title:"Decision needed",text:"recipe-app",icon:null,stay:99});
addChange({kind:"note",text:"Next meeting to join: Engineering weekly · 16:00"});
