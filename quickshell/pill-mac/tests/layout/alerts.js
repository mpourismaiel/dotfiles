// Sample cards for the layout tool: "alerts=all&look=orbit&colors=...&light=1".
const Q=new URLSearchParams(location.search),T=Date.now()/1000;
document.documentElement.style.background="#7d8894";
setLook({look:Q.get("look")||"editorial",colors:Q.get("colors")?.split(","),light:!!Q.get("light")});
const habit={id:"habits",kind:"habits",key:"habits",keep:true};
if(Q.get("alerts")==="habit")addAlert({...habit,title:"Stop by midnight",text:"You kept going past midnight on 5 of 6 days, typically for 1 h 20 min"});
else if(Q.get("alerts")==="habits")addAlert({...habit,title:"3 habits to look at",text:"Stop by midnight · Take a break every 90 minutes · No meetings 15:00 to 17:00"});
// The page draws the picture, as in the Pill: a hidden copy of it is asked here.
else if(Q.get("suggest")){
  const page=document.createElement("iframe"),kind=Q.get("suggest");page.style.cssText="position:fixed;visibility:hidden;width:1000px;height:600px";
  page.src="pill.html?page=idle&look="+(Q.get("look")||"editorial")+"&made="+(Q.get("made")||"");
  page.onload=()=>{const s=page.contentWindow.eval("SUGGEST."+kind);addAlert({...s,kind:"suggest",id:"suggest",key:"suggest",keep:true,text:s.why,mock:page.contentWindow.suggestMock(s),button:"Try it",no:"No"});page.remove()};
  document.body.append(page);
}
else{
addAlert({kind:"tasks",title:"4 tasks for today",tasks:[{index:1,title:"Call the bank"},{index:2,title:"Send the signed contract back to the housing office"},{index:3,title:"Renew passport",since:"since 24 Dec"}],more:1,stay:99});
addAlert({kind:"meeting",title:"Product design sync",text:"14:00 – 14:30 · Work",button:"Join",start:T+(+Q.get("in")||221),lead:300,stay:99});
addAlert({app:"Emacs",title:"Decision needed",text:"recipe-app",icon:null,stay:99});
addChange({kind:"note",text:"Next meeting to join: Engineering weekly · 16:00"});
}
