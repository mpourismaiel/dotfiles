// Utilities share the Pill's calendar and local settings, independent of Git.
let selectedPlayer="System";
let tool=HOST.tools?.[0]||"Habits",weekOffset=0,clockOffset=0,utilityResult={},journal={};
const tools=HOST.tools||["Habits","Games","Clocks","Memos","Devices","Shelf","Capture","Studio","Voice","Storage","Updates","Activity"];
// Capture on the Tools page takes a picture at once, so its page goes by what else it does.
const toolName=(name=tool)=>name==="Capture"?"Record":name;
function saveJournal(){
  send("journal",journal);
  render();
}
function utilityUpdate(reply){
  utilityResult[reply.kind]=reply;
  if(reply.kind==="Devices")trayPaint();
  if(data.page==="tools"&&(tool===reply.kind||tool==="Devices"&&reply.kind==="Player")&&!root.querySelector("input:focus,textarea:focus"))render();
}
function openTool(name){pendingTool=name}
function hintsPanel(){
  const found=list(data.hints);
  if(!found.length)return"";
  return'<div class="hints"><h4>Found in your usage · '+found.length+'</h4>'+found.map(h=>
    '<div class="hint"><input value="'+esc(h.name)+'" data-hint="'+esc(h.id)+'" maxlength="40" aria-label="Habit name">'+btn("Track","hintTrack",h.id,"active","Add to your habits")+btn("×","hintGone",h.id,"","Not for me")+'<small>'+esc(h.why)+'</small></div>').join("")+'</div>';
}
function habits(){
  const now=new Date(),start=shift(now,weekOffset*7-(now.getDay()+6)%7);
  const days=Array.from({length:7},(_,i)=>key(shift(start,i)));
  return hintsPanel()+forest()+'<div class="row">'+btn("‹","week",-1)+days[0]+btn("Today","week",0)+btn("›","week",1)+'</div>'+
    '<p>Click a day to cycle through done, missed, frozen and unmarked.</p>'+
    list(journal.habits).map((h,i)=>{
      let streak=0;
      for(let n=h.days[key(now)]?0:1;n<=Object.keys(h.days).length+1;n++){
        const v=h.days[key(shift(now,-n))];
        if(v===1)streak++;else if(v!==3)break;
      }
      return '<div class="habit"><strong>'+esc(h.name)+'<small>'+streak+' streak · '+days.filter(d=>h.days[d]===1).length+'/7</small></strong>'+
        days.map(d=>btn('<small>'+d.slice(5)+'</small>'+["○","🌳","×","❄"][h.days[d]||0],"habit",i+"|"+d,h.days[d]===1?"active":"")).join("")+
        btn("×","dropHabit",i,"","Remove habit")+'</div>';
    }).join("")+'<div class="row"><input id="newHabit" maxlength="60" placeholder="Habit name">'+btn("+ Add","newHabit")+'</div>';
}
function clocks(){
  const zones=Intl.supportedValuesOf?.("timeZone")||["UTC","Asia/Tokyo","Europe/London","America/New_York"];
  return '<div class="row"><input id="zone" list="zoneList" placeholder="Search city or time zone"><datalist id="zoneList">'+zones.map(z=>'<option value="'+z+'">').join("")+'</datalist>'+btn("Add","zoneAdd")+btn("Live","liveClock")+'</div>'+
    '<input id="offset" aria-label="Clock offset in minutes" type="range" min="-1440" max="1440" step="15" value="'+clockOffset+'"><div id="clockRows">'+clockRows()+'</div>';
}
function workingHours(d,z){
  const h=Number(d.toLocaleString("en-GB",{timeZone:z,hour:"2-digit",hourCycle:"h23"}));
  const day=d.toLocaleString("en-GB",{timeZone:z,weekday:"short"});
  return !["Sat","Sun"].includes(day)&&h>=9&&h<17?"<small>09–17</small>":"";
}
function clockRows(){
  const d=new Date(Date.now()+clockOffset*60000);
  return (Array.isArray(journal.zones)?journal.zones:[Intl.DateTimeFormat().resolvedOptions().timeZone,"Europe/London","America/New_York"]).map((city,i)=>{return '<article class="city">'+btn("×","zoneRemove",i,"","Remove city")+'<small>'+esc(city.split("/").pop().replaceAll("_"," "))+'</small>'+
    '<h2>'+d.toLocaleTimeString("en-GB",{timeZone:city,hour:"2-digit",minute:"2-digit"})+'</h2>'+
    '<span>'+d.toLocaleDateString("en-GB",{timeZone:city,weekday:"short",month:"short",day:"numeric"})+'</span>'+
    '<em>'+d.toLocaleTimeString("en-GB",{timeZone:city,timeZoneName:"shortOffset"}).split(" ").pop()+'</em></article>'}).join("")+
    '<p class="delta">'+(clockOffset?((clockOffset>0?"+":"")+clockOffset/60+" h from now"):"Live · local time in each city")+"</p>";
}
const memoText=m=>typeof m==="string"?m:m.text;
function memoNote(m){
  if(typeof m==="string")return "";
  return '<small>'+(m.meeting?esc(m.meeting.title)+" · ":"")+new Date(m.at).toLocaleString("en-GB",{day:"numeric",month:"short",hour:"2-digit",minute:"2-digit"})+'</small>';
}
// Voice notes go with the meeting that is on, or the last one that began today.
function voiceMeeting(now=Date.now()){
  return synced().filter(e=>!e.allDay&&e.start<=now+6e5&&key(new Date(e.start))===key(new Date(now))).sort((a,b)=>b.start-a.start)[0];
}
function meetingMemos(e){
  return list(journal.memos).filter(m=>m.meeting&&m.meeting.start===e.start&&m.meeting.title===e.title);
}
function saveVoice(kind){
  const text=root.querySelector("#memo").value.trim();if(!text)return;
  delete utilityResult.Voice;
  if(kind==="task"){
    const line=text.replace(/\s+/g," ");
    entries.push({kind:"task",title:line.slice(0,120),date:key(new Date()),done:false});
    utilityResult.Voice={kind:"Voice",text:"Added to today's tasks"};
    send("save",entries);return render();
  }
  const e=kind==="meeting"&&voiceMeeting();
  journal.memos=[{text,at:Date.now(),...(e?{meeting:{title:e.title,start:e.start}}:{})},...list(journal.memos)];
  utilityResult.Voice={kind:"Voice",text:e?"Saved with "+e.title:"Saved in Memos"};
  saveJournal();
}
const recordTime=()=>{
  const from=utilityResult.Capture?.started;if(!from)return "";
  const s=Math.max(0,Math.floor(Date.now()/1000-from));return Math.floor(s/60)+":"+pad(s%60);
};
function capturePanel(r){
  const want=journal.record||{};
  const pick=(name,label,glyph)=>btn(icon(glyph)+label+(want[name]?" on":" off"),"recordPick",name,want[name]?"active":"");
  return (r.started?'<div class="recording"><i class="rec"></i><b>'+recordTime()+'</b>'+btn("Stop recording","record","stop","active")+'</div>':
    '<h4>Record</h4><div class="row recordRow">'+btn(icon("Windows")+"Whole screen","record","screen","captureTile")+btn(icon("Capture")+"An area","record","area","captureTile")+'</div>'+
    '<div class="noticeNav">'+pick("mic","Microphone","Voice")+pick("cam","Webcam","Webcam")+'</div>'+
    (r.file?'<div class="entry"><span>'+esc(r.file.split("/").pop())+'</span>'+btn("Open","record","open")+btn("Show in Finder","record","show")+'</div>':""))+
    '<h4>Picture</h4>'+[["Capture","Area to Studio","utility","Review"],["Clipboard","Area to clipboard","capture",""],["Windows","Mac capture toolbar","utility","Record"],["Studio","Open Studio","tool","Studio"]].map(([g,t,a,v])=>btn(icon(g)+t,a,v,"captureTile")).join("");
}
function memoPanel(){
  return '<textarea id="memo" placeholder="Private local memo"></textarea>'+btn("Save memo","addMemo")+
    list(journal.memos).map((m,i)=>'<article>'+memoNote(m)+esc(memoText(m))+btn("Copy","memoCopy",i)+btn("×","memoDelete",i)+'</article>').join("");
}
function shelfTick(items){
  if(tool==="Shelf")utilityUpdate({kind:"Shelf",items});
}
document.addEventListener("change",e=>{
  if(e.target.id==="brightness")send("brightness",Number(e.target.value)/100);
});
function toolIcon(name){
  Object.assign(symbols,{
    Habits:"M12 21V10M12 15Q3 15 3 6Q12 6 12 15M12 11Q12 3 21 3Q21 11 12 11",
    Clocks:"M21 12a9 9 0 1 1-18 0 9 9 0 1 1 18 0M12 7v5l4 2",
    Memos:"M5 3h14v13l-5 5H5zM14 21v-5h5M8 8h8M8 12h5",
    Devices:"M3 14v-3a9 9 0 0 1 18 0v3M3 13h4v7H3zM17 13h4v7h-4z",
    Shelf:"M3 13l3-9h12l3 9v7H3zM3 13h6l1 3h4l1-3h6",
    Studio:"M4 20l1-5L17 3l4 4L9 19zM14 6l4 4",
    Voice:"M9 6a3 3 0 0 1 6 0v5a3 3 0 0 1-6 0zM5 11a7 7 0 0 0 14 0M12 18v3",
    Webcam:"M3 7h12v10H3zM15 11l6-4v10l-6-4",
    Silent:"M3 9h4l5-5v16l-5-5H3zM16 9l6 6m0-6-6 6",
    Storage:"M3 14l3-10h12l3 10v6H3zM3 14h18M16 17h2",
    Updates:"M4 10a8 8 0 0 1 14-4l2 3M20 4v5h-5M20 14a8 8 0 0 1-14 4l-2-3M4 20v-5h5",
    Settings:"M12 8a4 4 0 1 0 0 8 4 4 0 1 0 0-8M12 2v3M12 19v3M2 12h3M19 12h3M5 5l2 2M17 17l2 2M5 19l2-2M17 7l2-2",
    Activity:"M2 12h5l3-8 4 16 3-8h5"
  });
  return icon(name);
}
function toolsPanel(){
  const glyph=toolIcon(tool);
  const r=utilityResult[tool]||{};
  let body="";
  if(tool==="Habits")body=habits();
  if(tool==="Games")body=gamesPanel();
  if(tool==="Clocks")body=clocks();
  if(tool==="Memos")body=memoPanel();
  if(tool==="Devices")body='<div class="duo">'+["Output","Input"].map(kind=>
    '<div><h4>'+icon(kind==="Output"?"Sound":"Voice")+kind+'</h4>'+
    (list(r.devices).map((d,i)=>kind!==d.kind?"":'<div class="device">'+
      btn('<i></i><span>'+esc(d.name)+'</span>',"device",i,d.active?"chosen":"","Select "+kind.toLowerCase())+
      (d.mutable?btn(icon(d.muted?"Silent":kind==="Output"?"Sound":"Voice"),"muteDevice",i,d.muted?"chosen":"",d.muted?"Unmute":"Mute"):"")+'</div>').join("")||"<p>No devices</p>")+'</div>').join("")+'</div>'+
    btn("Refresh","utility","Devices")+
    (Number.isFinite(r.brightness)?'<label>Display <input type="range" min="0" max="100" id="brightness" aria-label="Display brightness" value="'+Math.round(r.brightness*100)+'"></label>':"")+
    '<h4>Playback</h4>' +(can("players")?["System","Music","Spotify"]:[]).map(x=>btn(x,"player",x,selectedPlayer===x?"active":"")).join("")+
    '<p>'+esc(utilityResult.Player?.text||"")+'</p>'+["Previous","Play / pause","Next"].map((x,i)=>btn(x,"media",i)).join("");
  if(tool==="Shelf")body=btn("Keep current clipboard","shelf","add")+btn("Clear","shelf","clear")+
    '<p>Copy files in Finder, a link, text or an image, then keep it here for 15 minutes.</p>'+
    list(r.items).map((x,i)=>'<div class="entry"><span>'+esc(x.label.slice(0,80))+' · '+Number(x.minutes)+' min</span>'+
      btn("Copy","shelf","copy:"+i)+btn("×","shelf","remove:"+i)+'</div>').join("");
  if(tool==="Capture")body=capturePanel(r);
  if(tool==="Studio")body=studioPanel();
  if(tool==="Voice"){
    const near=voiceMeeting();
    body=btn("Start recording","utility","Voice")+btn("Stop & transcribe","utility","Stop")+btn("Cancel","utility","Cancel")+
      '<p>Turned into text on this Mac. The sound is deleted after.</p>'+
      (r.transcript?'<textarea id="memo" dir="auto">'+esc(r.transcript)+'</textarea><div class="row voiceSave">'+btn("Task for today","voiceSave","task")+
        (near?btn("Note for "+esc(near.title),"voiceSave","meeting"):"")+btn("Memo","voiceSave","memo")+btn("Discard","discardTranscript")+'</div>':"");
  }
  if(["Storage","Updates"].includes(tool))body=btn(tool==="Storage"?"Scan folders":"Check for updates","utility",tool)+btn("Stop","utility","Stop"+tool)+
    '<p>Read only. No files are removed and no updates are installed.</p>';
  if(tool==="Activity")body=btn("Refresh","utility","Activity")+
    list(r.items).map((item,i)=>btn(esc(item.ws+" · "+item.name+" · "+item.status),"activityFocus",i,item.status==="blocked"?"active":"")).join("")+
    '<p>Running developer tools on this Mac</p>';
  return '<div class="utility"><h2>'+glyph+toolName()+'</h2>'+body+
    (r.text?'<pre>'+esc(r.text)+'</pre>':"")+"</div>";
}
function toolOpened(name){
  send("used",name);
  if(name==="Shelf"){delete utilityResult.Shelf;send("shelf",{action:"refresh"})}
  if(["Devices","Activity"].includes(name))send("utility",name);
}
function toolAction(a,v){
  if(a==="record"){send("record",["stop","open","show"].includes(v)?v:{...journal.record,area:v==="area"});return true}
  if(a==="recordPick"){journal.record={...journal.record,[v]:!journal.record?.[v]};saveJournal();return true}
  if(a==="voiceSave"){saveVoice(v);return true}
  if(a==="activityFocus"){send(a,utilityResult.Activity.items[v]);return true}
  if(a==="shelf"){
    const [action,index]=v.split(":");send("shelf",{action,index:+index+1||0});return true;
  }
  if(a==="tool"){tool=v;render();toolOpened(v);return true}
  if(a==="hourMode"){journal.twelve=!journal.twelve;saveJournal();return true}
  if(a==="week"){weekOffset=+v?weekOffset+(+v):0;render();return true}
  if(a==="hintTrack"||a==="hintGone"){
    if(a==="hintTrack"){
      const input=[...root.querySelectorAll("[data-hint]")].find(i=>i.dataset.hint===v);
      const name=(input?input.value:"").trim();
      if(name&&!list(journal.habits).some(h=>h.name.toLowerCase()===name.toLowerCase()))journal.habits=[...list(journal.habits),{name,days:{}}];
      send("journal",journal);
    }
    data.hints=list(data.hints).filter(h=>h.id!==v);
    send(a==="hintTrack"?"hintTaken":"hintGone",v);render();return true;
  }
  if(a==="newHabit"){
    const name=root.querySelector("#newHabit").value.trim();if(!name)return true;
    journal.habits=[...list(journal.habits),{name,days:{}}];
  }else if(a==="habit"){
    const [i,d]=v.split("|");if(d>key(new Date()))return true;
    const h=journal.habits[i];
    if(Array.isArray(h.days))h.days={};
    const days=h.days;
    days[d]=((days[d]||0)+1)%4;
  }else if(a==="dropHabit"){
    if(!confirmRemoval(a,v))return true;
    journal.habits.splice(+v,1);
  }else if(a==="zoneAdd"||a==="zoneRemove"){
    if(!Array.isArray(journal.zones))journal.zones=[Intl.DateTimeFormat().resolvedOptions().timeZone,"Europe/London","America/New_York"];
    if(a==="zoneRemove")journal.zones.splice(+v,1);
    else{
      const input=root.querySelector("#zone");
      input.setCustomValidity("");
      const value=input.value.trim();
      try{const z=new Intl.DateTimeFormat("en",{timeZone:value}).resolvedOptions().timeZone;
        if(!journal.zones.includes(z))journal.zones.push(z);
      }catch{input.setCustomValidity("Select a city from the list");input.reportValidity();return true}
    }
  }else if(a==="liveClock"){clockOffset=0;render();return true}
  else if(a==="addMemo"){
    const m=root.querySelector("#memo").value.trim();if(!m)return true;
    journal.memos=[m,...list(journal.memos)];tool="Memos";
  }else if(a==="memoDelete"){if(!confirmRemoval(a,v))return true;journal.memos.splice(+v,1)}
  else if(a==="memoCopy"){send("textCopy",memoText(journal.memos[v]));return true}
  else if(a==="discardTranscript"){delete utilityResult.Voice;render();return true}
  else if(a==="device"||a==="muteDevice"){send("audioDevice",{...utilityResult.Devices.devices[v],mute:a==="muteDevice"});return true}
  else if(a==="utility"){send(a,v);return true}
  else if(a==="player"||a==="media"){
    if(a==="player"){selectedPlayer=v;delete utilityResult.Player;render()}
    if(selectedPlayer!=="System")send("media",{player:selectedPlayer,command:a==="media"?+v:3});
    else if(a==="media")send(a,+v);
    return true;
  }
  else if(a==="studio"){studioAction(v);return true}
  else return false;
  saveJournal();return true;
}
function confirmRemoval(a,v){
 const b=root.querySelector('[data-action="'+a+'"][data-value="'+v+'"]');
 if(b.textContent==="Remove?")return true;
 b.textContent="Remove?";return false;
}
function due(plan,day){
  if(day<plan.date)return false;
  if(plan.repeat==="Weekly")return Math.round((date(day)-date(plan.date))/86400000)%7===0;
  const last=new Date(date(day).getFullYear(),date(day).getMonth()+1,0).getDate();
  return +day.slice(-2)===Math.min(last,+plan.date.slice(-2));
}
function planned(day){
 return list(journal.plans).filter(p=>due(p,day)&&!entries.some(e=>e.plan===p.id&&e.date===day));
}
function plansPanel(){
 return '<p>Start on '+selected+'. Confirm a due entry to post it once.</p>'+
  '<div class="row"><select id="freq"><option>Monthly</option><option>Weekly</option></select>'+
  btn(journal.remind?"23:00 reminder on":"23:00 reminder off","planRemind")+'</div>'+
  list(journal.plans).map((p,i)=>'<div class="entry"><span>'+esc(p.title)+' · '+esc(p.repeat)+' · '+esc(p.amount)+' '+esc(p.currency)+'</span>'+
    (planned(selected).includes(p)?btn("Confirm","planPost",i):"")+btn("×","planRemove",i)+'</div>').join("");
}
function planAction(a,v){
 if(a==="planRemind")journal.remind=!journal.remind;
 else if(a==="planCreate"){
   const f=root.querySelector("form");
   if(!f.reportValidity())return;
   const x=Object.fromEntries(new FormData(f));
   journal.plans=[...list(journal.plans),{...x,date:selected,repeat:root.querySelector("#freq").value,id:Date.now()}];
 }else if(a==="planRemove"){if(!confirmRemoval(a,v))return;journal.plans.splice(+v,1)}
 else if(a==="planPost"){
   const p=journal.plans[v];
   if(!planned(selected).includes(p))return;
   entries.push({kind:"finance",date:selected,title:p.title,amount:p.amount,currency:p.currency,plan:p.id});
   send("save",entries);return;
 }
 saveJournal();
}
function fuzzy(text,query){
 let i=0;for(const c of text.toLowerCase())if(c===query[i])i++;
 return i===query.length;
}
