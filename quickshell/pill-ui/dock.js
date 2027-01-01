// The bar around the notch. Each kind in bars (themes.js) has a closed and an
// open form drawn here. Pages drop below it. Original draws itself in pill.js.
const dock=document.createElement("div");
dock.id="dock";
document.body.prepend(dock);
// Pages reached through the Tools capsule, so they lead back to it.
const menuPages=["calendar","agenda","finance","done","clipboard","emoji","weather","appearance","tools"];
let dockMark="";
function nextMeeting(){
  const now=Date.now();
  const local=entries.filter(e=>e.kind==="meeting"&&e.time).map(e=>+new Date(e.date+"T"+e.time));
  return synced().filter(e=>!e.allDay).map(e=>e.start).concat(local)
    .map(start=>Math.ceil((start-now)/60000)).filter(n=>n>=0&&n<=10).sort((a,b)=>a-b)[0];
}
// What the closed bar says on its right: the most urgent thing, or the date.
function dockNote(){
  const soon=data.private?null:nextMeeting(), later=data.private?0:list(data.later).length;
  return {soon,later,text:data.live?'<i class="rec"></i>'+esc(data.live):recordTime()?'<i class="rec"></i>'+recordTime():data.private?icon("Shield")+"Private":data.focus?.kind?icon("Focus")+"Focus":soon!=null?icon("Agenda")+(soon?soon+" min":"Now"):
    alerts.length?icon("Mail")+alerts.length+(later?" "+icon("Later")+later:""):fmt(new Date(),false,{weekday:"short",day:"numeric"})};
}
const wings=(left,right,rest="")=>'<div class="wing">'+left+'</div><div class="wing">'+right+'</div>'+rest;
const openKey=(label,cls)=>btn(label,"open","home",cls,"Open controls");
const closedBars={
  capsules:n=>wings(openKey(clock(),"capsule clock"),openKey(n.text,"capsule note"+n.urgent)),
  // One pill for each thing there is to say. In private and at rest it says no more than that.
  satellites:n=>{
    const quiet=!!data.focus?.kind, unread=data.private?0:alerts.length, air=data.onAir||{};
    const sat=(html,cls,title="Open controls")=>html?btn(html,"open","home","sat "+cls,title):"";
    const news=data.private?icon("Shield"):(quiet||unread?icon(quiet?"Focus":"Mail"):"")+(unread||"")+(n.later?'<span class="kept">'+icon("Later")+n.later+'</span>':"");
    const live=recordTime()?'<i class="rec"></i>'+recordTime():data.onAir?(air.sharing?icon("Cast"):"")+(air.camera?icon("Webcam"):""):data.live?'<i class="rec"></i>'+esc(data.live):"";
    return wings(sat(n.soon!=null&&icon("Calendar")+(n.soon?n.soon+"m":"Now"),"meeting","Next meeting")+sat(clock(),"clock"),
      sat(news,"news",data.private?"Private":"Inbox and Later")+sat(live,"live",data.live||"Recording"));
  },
  island:n=>wings(openKey(clock(),"plain clock"),openKey(n.text,"plain note"+n.urgent)),
  side:n=>wings("",openKey('<b>'+clock()+'</b><i></i>'+n.text,"capsule both"+n.urgent)),
  // Left fills with the day. Right has a mark for each alert and for a near meeting.
  line:n=>{const d=new Date(),day=(d.getHours()*60+d.getMinutes())/14.4;
    return wings(openKey('<i style="width:'+day+'%"></i>',"thread"),openKey(n.soon!=null?'<i class="soon" style="width:'+Math.max(8,100-n.soon*10)+'%"></i>':
      '<s></s>'.repeat(data.private?0:Math.min(8,alerts.length)),"thread marks"))},
  beads:n=>wings(openKey(clock(),"bead clock"),n.soon!=null||data.private||data.focus?.kind?openKey(n.text,"bead note"+n.urgent):
    openKey('<s></s>'.repeat(Math.min(6,alerts.length))||icon("Launcher"),"bead marks")),
  fan:n=>openKey('<b>'+clock()+'</b><span>'+n.text+'</span>',"hang"+n.urgent),
  ...objectBars
};
function dockKeys(n){
  const current={meeting:"menu",...Object.fromEntries(menuPages.map(p=>[p,"menu"]))}[data.page]||(data.page==="inbox"&&laterView?"later":data.page);
  const key=(id,glyph,label,count="",title=label,cls="")=>
    '<button data-action="dock" data-value="'+id+'" class="'+(current===id?"on ":"")+cls+'" title="'+title+'" aria-label="'+title+(count?", "+count:"")+'">'+
    glyph+(label?'<span>'+label+'</span>':"")+(count?'<em>'+count+'</em>':"")+'</button>';
  const bar=data.bar||"capsules", small=["island","beads","fan"].includes(bar);
  const keys={
    launcher:key("launcher",icon("Search"),"Apps","","Launcher"), windows:key("windows",icon("Windows"),"Windows"),
    clock:key("clock","<b>"+clock()+"</b>",n.soon!=null?(n.soon?"in "+n.soon+"m":"now"):fmt(new Date(),false,{weekday:"short"}),"","Clock and agenda","clock"),
    today:key("clock",icon("Agenda"),"Today","","Clock and agenda"),
    inbox:key("inbox",icon(data.focus?.kind?"Focus":data.private?"Shield":"Mail"),"Inbox",alerts.length||""), later:key("later",icon("Later"),"Later",n.later||""),
    tray:key("tray",icon("Tray"),"Tray"), menu:key("menu",icon("Launcher"),"Tools"),
    pin:'<button data-action="pin" class="pin'+(data.pinned?" on":"")+'" aria-pressed="'+!!data.pinned+'" title="'+(data.pinned?"Unpin":"Keep open")+'">'+icon("Pin")+'</button>'};
  // Each place on the bar shows the key that belongs there now. See dockSides.
  const at=dockOrder(), put=place=>keys[at[place]==="clock"&&small?"today":at[place]];
  return {key,apps:put("launcher"),windows:put("windows"),clock:put("clock"),inbox:put("inbox"),later:put("later"),tray:put("tray"),menu:put("menu"),time:keys.clock,mail:keys.inbox,pin:keys.pin};
}
const capsule=(html,cls="")=>'<div class="capsule '+cls+'">'+html+'</div>';
const openBars={
  ...Object.fromEntries(Object.keys(objects).map(id=>[id,openObject(id)])),
  capsules:k=>wings(capsule(k.apps)+capsule(k.windows+k.clock),capsule(k.inbox+k.later,"deep")+capsule(k.tray+k.menu+k.pin)),
  satellites:k=>{
    const sats=(html,cls="")=>'<div class="sats '+cls+'">'+html+'</div>';
    const faces=data.private||data.focus?.kind?[]:[...new Set(alerts.map(a=>pic(data.alertIcons?.[a.app])))].filter(Boolean).slice(0,3);
    const inbox=faces.length?k.key("inbox",'<span class="who">'+faces.map(f=>'<img alt="" src="'+f+'">').join("")+'</span>',"Inbox",alerts.length):k.mail;
    return wings(sats(k.apps+k.windows+k.clock),sats(k.inbox+k.later,"night")+sats(k.tray+k.menu+k.pin)).replace(k.mail,()=>inbox);
  },
  side:k=>wings("",capsule(k.clock+k.apps+k.windows+k.inbox+k.later+k.tray+k.menu+k.pin)),
  line:(k,n)=>{
    const next=data.private?null:synced().filter(e=>!e.allDay&&e.start>Date.now()&&e.start<new Date().setHours(24,0,0,0)).sort((a,b)=>a.start-b.start)[0];
    return wings(k.apps+k.windows+k.clock+'<i></i>'+(next?go('<span class="next">'+esc(next.title)+' · '+new Date(next.start).toLocaleTimeString("en-GB",{hour:"2-digit",minute:"2-digit"})+(next.room?" · "+esc(next.room):"")+'</span>',"agenda"):""),
      k.inbox+k.later+'<i></i>'+k.tray+k.menu+k.pin)},
  island:(k,n)=>data.page==="home"?wings(k.time,openKeyless(n)+k.pin)+'<div class="keys">'+k.apps+k.windows+k.clock+k.inbox+k.later+k.tray+k.menu+'</div>':
    wings(k.apps+k.windows+k.clock,k.inbox+k.later+k.tray+k.menu),
  beads:k=>wings(k.apps+k.windows+k.clock,k.inbox+k.later+k.tray+k.menu+k.pin),
  fan:(k,n)=>data.page==="home"?[k.apps,k.windows,k.clock,k.inbox,k.later,k.tray,k.menu].map((html,i)=>{
      const a=Math.PI*(i+.42)/6.84;return '<div class="petal" style="--i:'+i+';--x:'+Math.round(-Math.cos(a)*196)+'px;--y:'+Math.round(Math.sin(a)*112)+'px">'+html+'</div>'}).join("")+
    '<div class="heart"><b>'+clock()+'</b><span>'+n.text+'</span></div>':closedBars.fan(n)
};
const openKeyless=n=>go(n.text,"clock","Clock and agenda");
function drawDock(){
  const on=data.layout==="capsules", doc=document.documentElement;
  doc.classList.toggle("capsules",on);
  dock.hidden=!on;
  if(!on)oldBar?.remove();
  forged.hidden=!on||!objects[data.bar];
  if(!on){dockMark="";hangOut(null);return}
  const size=data.dock, bar=data.bar||"capsules", rest=data.page==="idle", n=dockNote();
  n.urgent=n.soon!=null?" soon":"";
  const html=rest?closedBars[bar](n):openBars[bar](dockKeys(n),n);
  const form=bar+(rest?" rest":data.page==="home"?" open":" open paged")+(size.labels?"":" short"), was=dock.dataset.form;
  // Movement belongs to a bar that takes another shape. A page below the same bar, or
  // news on it, only changes what the keys say.
  const shape=dockShape(), moves=!!was&&shape!==barShape, from=moves&&!reduced.matches?leaveBar():0;
  barShape=shape;
  doc.dataset.bar=bar;doc.dataset.camera=size.camera?"":"none";
  dock.style.cssText="--camera:"+size.camera+"px;--unit:"+size.h/37+";width:"+size.w+"px;height:"+size.h+"px;"+(bar==="side"?"left:"+size.x+"px;transform:none":"");
  doc.style.setProperty("--drop",(size.h+(size.gap??8))+"px");
  forged.style.cssText=dock.style.cssText;
  drawHanging();
  if(form+html===dockMark)return;
  dockMark=form+html;
  // A new alert nudges an object bar once.
  if(rest&&objects[bar]&&!reduced.matches&&alerts.length>landed){
    was===form&&dock.classList.add("landed");Scenes.stir(1800);clearTimeout(landing);
    landing=setTimeout(()=>dock.classList.remove("landed"),600);
  }
  landed=alertsSeen();
  dock.className=form+(objects[bar]?" objects"+(Forge.ready()?"":" flat"):"")+["entering","landed"].filter(c=>!moves&&dock.classList.contains(c)).map(c=>" "+c).join("");dock.dataset.form=form;
  // The same keys stay in place, so one that is pressed, pointed at or has the keyboard keeps it.
  if(moves||!was)dock.innerHTML=html;
  else{const next=document.createElement("template");next.innerHTML=html;patch(dock,next.content)}
  if(moves&&!reduced.matches){
    if(bar==="capsules"||bar==="satellites")dock.animate([{opacity:from,translate:rest?"0":"0 "+-(bar==="satellites"?9:3)*(1-from)+"px"},{opacity:1,translate:"0"}],{duration:rest?200:240,easing:"cubic-bezier(.22,.7,.2,1)",id:"bar"});
    dock.classList.add("entering");Scenes.stir(data.page==="idle"?900:6000);clearTimeout(entering);
    entering=setTimeout(()=>{dock.classList.remove("entering");forged.classList.remove("entering")},520);
  }
  forged.className="forged "+dock.className;paintDock();
  if(HOST.regions)sendRegions();
}
// The old form of the bar fades out below the new one and takes no clicks. When it turns
// back halfway, the new form starts as visible as it still was. Objects draw their own way.
let oldBar=null, barShape="";
const dockShape=()=>[data.bar||"capsules",data.page==="idle",data.dock.w,data.dock.h].join();
function leaveBar(){
  const back=clear(oldBar), now=clear(dock);
  oldBar?.remove();oldBar=null;
  dock.getAnimations().filter(a=>a.id==="bar").forEach(a=>a.cancel());
  if(dock.classList.contains("objects"))return 0;
  const gone=oldBar=dock.cloneNode(true);
  gone.classList.remove("entering","landed");gone.classList.add("leaving");gone.inert=true;gone.setAttribute("aria-hidden","true");
  dock.after(gone);
  gone.animate([{opacity:now},{opacity:0}],{duration:170,easing:"ease-out",fill:"forwards"}).onfinish=()=>{gone.remove();if(oldBar===gone)oldBar=null};
  return back;
}
// Make what is in one element the same as in another, and keep every part that already is.
function patch(old,next){
  const to=[...next.childNodes];
  while(old.childNodes.length>to.length)old.lastChild.remove();
  to.forEach((n,i)=>{
    const o=old.childNodes[i];
    if(!o)return old.append(n);
    if(o.nodeName!==n.nodeName)return o.replaceWith(n);
    if(n.nodeType===3){if(o.data!==n.data)o.data=n.data;return}
    for(const {name} of [...o.attributes])if(!n.hasAttribute(name))o.removeAttribute(name);
    for(const {name,value} of n.attributes)if(o.getAttribute(name)!==value)o.setAttribute(name,value);
    patch(o,n);
  });
}
let entering, landing, landed=1/0;
function dockAction(a,v){
  if(a==="dock"){
    const later=v==="later", page=later?"inbox":v;
    const same=data.page===page&&(page!=="inbox"||laterView===later);
    if(same)send("open","home");
    else if(data.page==="inbox"&&page==="inbox"){laterView=later;render();drawDock()}
    else{wantLater=later;send("open",page)}
    return true;
  }
  if(a==="toolOpen"){pendingTool=v;send("open","tools");return true}
  if(a==="launchRow"){launchRow(+v);return true}
  if(a==="launchTab"){launcherShow(v);return true}
  if(a==="launchMenuRow"){launcherMenuRun(+v);return true}
  if(a==="gamePick"||a==="gameStart"){gameAction(a,v);return true}
  if(netAction(a,v))return true;
  if(a==="pin"||a==="spotlight"){send(a);return true}
  if(a==="micMute"){send("audioDevice",{...trayDevices().find(d=>d.kind==="Input"),mute:true});return true}
  if(a==="trayWifiName"){requestQuick("wifi","request");return true}
  if(a==="trayMute"){requestQuick("sound","mute");return true}
  return false;
}
let pendingTool="";

// Clock and agenda: daylight, your cities and today's meetings on one page.
function clockPage(){
  const today=key(new Date()), cities=Array.isArray(journal.zones)?journal.zones:["Europe/London","America/New_York"];
  const here=zoneName(), offset=z=>{
    const at=zone=>+new Date(new Date().toLocaleString("en-US",{timeZone:zone}));
    const h=Math.round((at(z)-at(here))/900000)/4;
    return h?(h>0?"+":"−")+Math.abs(h)+" h":"Same time";
  };
  const place=c=>esc(c.split("/").pop().replaceAll("_"," "));
  const tasks=entries.filter(e=>e.kind==="task").concat(orgTasks).filter(e=>!e.done&&e.date&&e.date<=today);
  return '<div class="skypanel daylight"><div><small>'+place(here)+'</small><b>'+clock()+'</b>'+fmt(new Date(),false,{weekday:"long",day:"numeric",month:"long"})+
      '</div><div class="horizon">'+panorama()+'</div>'+go("Calendar","calendar")+'</div>'+
    '<div class="cities">'+cities.filter(c=>c!==here).slice(0,6).map(c=>'<article><small>'+place(c)+'</small><b>'+
      new Date().toLocaleTimeString("en-GB",{timeZone:c,hour:"2-digit",minute:"2-digit"})+'</b><span>'+offset(c)+'</span></article>').join("")+'</div>'+
    btn("Edit cities","toolOpen","Clocks","quiet")+
    connectorNote()+meetingList(today)+(tasks.length?'<h4>Tasks</h4>'+rows(tasks):"")+
    '<div class="row">'+go("Open agenda","agenda")+'</div>';
}

let trayState={};
const trayDevices=()=>list(utilityResult.Devices?.devices).filter(d=>d.active);
function trayPage(){
  if(trayView)return netPage();
  const s=trayState, tile=(glyph,name,text,action,value="",on=false)=>
    '<button class="trayTile'+(on?" on":"")+'" data-action="'+action+'" data-value="'+value+'">'+icon(glyph)+'<span>'+name+'<small>'+esc(text||"…")+'</small></span></button>';
  const mic=trayDevices().find(d=>d.kind==="Input"), light=utilityResult.Devices?.brightness, sound=s.sound||{};
  const bar=(glyph,id,label,value,button="")=>'<div class="trayBar">'+(button||icon(glyph))+'<input type="range" id="'+id+'" min="0" max="100" aria-label="'+label+'" value="'+Math.round(value)+'"></div>';
  const battery=typeof data.battery==="object"?data.battery:{level:data.battery};
  return (sound.level!=null?bar("Sound","trayVolume","Output volume",sound.level,btn(icon(sound.muted?"Silent":"Sound"),"trayMute","",sound.muted?"on":"",sound.muted?"Unmute":"Mute")):"")+
    (Number.isFinite(light)?bar("Brightness","brightness","Display brightness",light*100):"")+
    '<div class="trayGrid">'+
    tile("WiFi","Wi-Fi",data.private?"Private":s.wifi?.text,"net","wifi",s.wifi&&!["Off","Not connected"].includes(s.wifi.text))+
    tile("Bluetooth","Bluetooth",data.private?"Private":s.bluetooth?.text,"net","bluetooth",s.bluetooth?.on)+
    (battery?.level!=null?tile("Battery","Battery",Math.round(battery.level)+"%","settings","battery"):"")+
    (mic?.mutable?tile(mic.muted?"Silent":"Voice","Microphone",mic.muted?"Muted":"On","micMute","",!mic.muted):"")+
    tile("Shield","Privacy",data.private?"On":"Off","presentation","",data.private)+
    tile("Capture","Capture","Select an area","capture")+'</div>'+
    '<h4>Focus'+(data.focus?.kind?" · "+focusLabel().slice(2):"")+'</h4><div class="noticeNav">'+
    (data.focus?.kind?btn("End focus","focusSet","off","active"):
      [25,50,90,0].map(n=>btn(n?n+" min":"No limit","duration",n,n===focusMinutes?"active":"")).join("")+"<i></i>"+
      btn("Quiet","focusSet","quiet")+(can("focusModes")?btn("Meetings only","focusSet","meetings"):""))+'</div>'+
    '<div class="row trayMore">'+btn("Devices and playback","toolOpen","Devices","quiet")+btn("Sound settings","settings","sound","quiet")+'</div>';
}
function trayRefresh(){
  for(const kind of ["sound","wifi","bluetooth"])requestQuick(kind);
  send("utility","Devices");
}
function trayPaint(){
  if(data.page!=="tray"||root.querySelector("input:active"))return;
  // A redraw while you type a password keeps the text, the cursor and the scroll place.
  const typed=root.querySelector("#netPassword"), at=typed?.selectionStart, had=typed&&document.activeElement===typed, scroll=root.querySelector(".netList")?.scrollTop;
  root.querySelector("section").innerHTML=trayPage();
  const field=root.querySelector("#netPassword");
  if(field&&typed){field.value=typed.value;if(had){field.focus();field.setSelectionRange(at,at)}}
  if(scroll)root.querySelector(".netList")?.scrollTo({top:scroll,behavior:"instant"});
  root.querySelectorAll('input[type="range"]').forEach(paintRange);
  if(data.battery)paintBattery(data.battery);
}
// Everything behind Tools, in one place. The launcher finds the same tools by name.
const toolTiles=HOST.tiles||[["Calendar","open","calendar"],["Agenda","open","agenda"],["Finance","open","finance"],["Done","open","done"],
  ["Clipboard","open","clipboard"],["Emoji","open","emoji"],["Weather","open","weather"],["Capture","capture",""],
  ["Record","toolOpen","Capture","Webcam"],["Studio","toolOpen","Studio"],["Voice","toolOpen","Voice"],["Memos","toolOpen","Memos"],
  ["Habits","toolOpen","Habits"],["Games","toolOpen","Games"],["Clocks","toolOpen","Clocks"],["Devices","toolOpen","Devices"],
  ["Shelf","toolOpen","Shelf"],["Activity","toolOpen","Activity"],["Storage","toolOpen","Storage"],["Updates","toolOpen","Updates"],["Appearance","open","appearance"]];
function menuPage(){
  return '<div class="menuGrid">'+orderedTiles().map(([name,a,v,glyph=name])=>btn(icon(glyph)+"<span>"+name+"</span>",a,v)).join("")+'</div>';
}
toolIcon("Habits"); // registers the shared tool icons once
dock.onclick=e=>root.onclick(e);
dock.onwheel=e=>send("volume",e.deltaY<0?5:-5);
dock.oncontextmenu=e=>{if(e.target.closest(".clock,.sat")){e.preventDefault();send("open","agenda")}};
root.addEventListener("input",e=>{
  if(e.target.id==="trayVolume")requestQuick("sound",+e.target.value);
});
setInterval(()=>{if(data.page==="idle"&&recordTime()){if(data.layout==="capsules")drawDock();else render()}
  else if(data.page==="tools"&&tool==="Capture"){const b=root.querySelector(".recording b");if(b)b.textContent=recordTime()}},1000);
setInterval(()=>{if(data.layout==="capsules")drawDock();if(data.page==="clock"&&!root.querySelector(":active")){const b=root.querySelector(".daylight b");if(b)b.textContent=clock()}},5000);
