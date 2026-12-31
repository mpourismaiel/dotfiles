// "Site-Building-F9.Maple (8 seats)" is floor 9, room Maple: keep "F9.Maple".
// A place without that shape is not shortened, so it gives nothing here.
function roomName(place){
  const found=String(place||"").replace(/\([^)]*\)?/g,"").split(/[;,\n]/).map(part=>
    /(?:^|[-\s])([a-z]{0,2}\d{1,3}\.\p{L}[^.:\/]*)$/iu.exec(part.trim())?.[1].trim()).filter(Boolean);
  return [...new Set(found)].join(", ");
}
const roomMark=e=>e.room?'<span class="room">'+esc(e.room)+'</span>':"";
let remote={labels:[],calendar:{},mail:{}};
function accountUpdate(snapshot){
  remote=snapshot;
  for(const e of list(remote.calendar.events)){
    e.room=roomName(e.location);
    if(e.account===remote.connectorLabel&&e.location!==undefined)
      Object.assign(e,conferenceLink([e.location,"",e.notes]));
  }
  // Lua times the alerts. It gets the events with their links already read.
  const now=Date.now();
  send("meetings",synced().filter(e=>!e.allDay&&(e.end||e.start)>now-36e5&&e.start<now+1728e5)
    .map(({title,start,end,account,link,room})=>({title,start,end,account,link,room})));
  if(["idle","home","clock","calendar","inbox","agenda","windows"].includes(data.page) && !root.querySelector("input:focus")) render();
}
function synced(){
  const seen=new Set();
  return list(remote.calendar.events).filter(e=>{
    if(!e.uid)return true;
    const id=JSON.stringify([e.account,e.uid.trim().toLowerCase(),e.start]);
    if(seen.has(id))return false;
    seen.add(id);return true;
  }).map(e=>{
    const d=new Date(e.start);
    return {...e,kind:e.allDay?"occasion":"meeting",date:key(d),time:e.allDay?"All day":pad(d.getHours())+":"+pad(d.getMinutes())};
  });
}
function connectorNote(){
  if(!remote.connector||data.private)return "";
  const kept=list(remote.calendar.events).some(e=>e.account===remote.connectorLabel);
  const text={loading:" is syncing…",signin:" needs a new sign-in. Press Refresh to try again."}[remote.connector]||" could not sync. Trying again soon.";
  return '<p class="connector">'+esc(remote.connectorLabel)+text+(kept?" Showing events from "+(remote.connectorAt?new Date(remote.connectorAt*1000).toLocaleString("en-GB",{weekday:"short",hour:"2-digit",minute:"2-digit"}):"the last sync")+".":"")+'</p>';
}
function accountsPanel(kind){
  if(!remote.labels.length||!can(kind))return "";
  const mail=kind==="mail", src=remote[kind];
  const ready=src.status==="ready";
  const status={loading:mail?"Reading Mail…":"Reading calendars…",closed:"Open Mail to sync",permission:"Calendar permission required",error:mail?"Mail did not answer. Trying again soon.":words.accountHelp};
  const controls=btn(ready||src.status==="loading"||mail&&src.status==="error"?"Refresh":mail?"Open Mail":"Allow access","sync",ready||src.status==="loading"?"refresh":kind)+btn("Accounts","accounts");
  return '<div class="row"><h4>'+(mail?"Mail":"Calendars")+'</h4><div>'+controls+'</div></div>'+
    (ready?src.late?"<p>"+(mail?"Mail":"Calendar")+" did not answer just now. This is the last list.</p>":"":'<p>'+esc(status[src.status]||"Waiting for access")+'</p>')+
    remote.labels.map((label,index)=>{
      if(mail && (data.page==="inbox"?inboxScope!=="All"&&inboxScope!==label:data.context&&data.context.account!==label))return "";
      const linked=mail?list(src.inboxes).find(x=>x.label===label):list(src.connected).includes(label);
      const existing=mail&&list(data.tabs).find(t=>t.account===label&&t.mail);
      const link=existing?btn("Open webmail ↗","tabFocus",encodeURIComponent(existing.id)):mail&&remote.web?.[index+1]?btn("Open webmail ↗","webmail",index+1):"";
      return '<div class="account"><strong>'+esc(label)+'</strong><em>'+
        (linked?mail?(linked.recent?"Recent · ":Number(linked.unread)+" unread ")+link:"Synced":remote.web?.[index+1]?
          link||btn(mail?"Open webmail ↗":"Web calendar ↗","web"+kind,index+1):ready?"Not linked":src.status==="loading"?"Reading…":"Pending")+'</em></div>'+
        (label===remote.connectorLabel&&remote.connector?connectorNote():mail&&!linked&&label===remote.connectorLabel&&remote.connectorReading?"<p>Reading mail…</p>":mail&&!linked&&remote.web?.[index+1]?"<p>Web only · Connect this account in Apple Mail for previews.</p>":"")+(linked&&mail?list(linked.messages).map(m=>'<div class="letter">'+
          (m.unread?"● ":"")+esc(m.subject)+'<small>'+esc(m.sender)+'</small></div>').join(""):"");
    }).join("");
}
// The meeting's time in a second city, from meetingZone in local.lua.
function cityTime(e,detail=false){
  const timeZone=typeof data==="undefined"?"":data.meetingZone;
  if(!timeZone||!e.start||e.allDay)return "";
  const format=(ms)=>new Date(ms).toLocaleString("en-GB",{timeZone,hour:"2-digit",minute:"2-digit",hourCycle:"h23"});
  const day=ms=>new Date(ms).toLocaleDateString("en-GB",{timeZone,day:"numeric",month:"short"});
  const local=new Date(e.start).toLocaleDateString("en-GB",{day:"numeric",month:"short"});
  try{return esc(timeZone.split("/").pop().replaceAll("_"," "))+" · "+(detail||day(e.start)!==local?day(e.start)+" ":"")+format(e.start)+
    (e.end&&e.end!==e.start?" – "+(day(e.end)!==day(e.start)?day(e.end)+" ":"")+format(e.end):"")}
  catch{return ""} // Not a time zone.
}
function meetingColor(e){
  const index=remote.labels.indexOf(e.account);
  return index<0?"local":"source"+(index%4);
}
let meetingOrigin="calendar",meetingRows=[], viewedMeeting=null, calendarScroll=0;
function meetingDetail(){
  const e=viewedMeeting;
  if(!e)return "<p>Select a meeting in Calendar.</p>";
  const when=ms=>new Date(ms).toLocaleTimeString([], {hour:"2-digit",minute:"2-digit"});
  const end=e.end?(key(new Date(e.end))!==e.date?" · "+fmt(new Date(e.end),false,{dateStyle:"medium"})+" ":" – ")+when(e.end):"";
  return '<div class="meetingDetail '+meetingColor(e)+'"><small>'+esc(e.account||"Local")+'</small><h2>'+
    esc(e.title||"Untitled event")+'</h2>'+fmt(new Date(e.start),false,{dateStyle:"full"})+" · "+when(e.start)+end+(cityTime(e)?"<small style=display:block>"+cityTime(e,true)+"</small>":"")+
    (e.location&&!/^https?:/i.test(e.location.trim())?"<h4>Where</h4>"+(e.room?"<strong>"+esc(e.room)+"</strong>":"")+(e.location.trim()===e.room?"":'<small dir="auto">'+esc(e.location)+"</small>"):"")+
    '<h4>Meeting link</h4>'+(e.link?btn(esc(e.link),"join","detail","meetingURL")+
      btn(e.conference?"Join meeting ↗":"Open link ↗","join","detail","join"):"No link in this invitation.")+
    (e.notes?'<h4>Meeting notes</h4><div class="meetingNotes" dir="auto">'+esc(e.notes)+'</div>':"")+
    (meetingMemos(e).length?'<h4>Your notes</h4>'+meetingMemos(e).map(m=>'<div class="meetingNotes" dir="auto">'+esc(m.text)+'</div>').join(""):"")+'</div>';
}
function meetingAction(action,value){
  if(action!=="details" && action!=="join")return false;
  const event=value==="detail"?viewedMeeting:meetingRows[Number(value)];
  if(!event)return true;
  if(action==="details"){
    meetingOrigin=data.page;calendarScroll=root.querySelector("aside")?.scrollTop||0;
    viewedMeeting=event;
    send("open","meeting");
  }else if(event.link)send("join",{account:event.account,link:event.link});
  return true;
}
function overlaps(event,events){
  return !!event.end&&events.some(other=>other!==event&&!other.allDay&&other.end&&
    other.start<event.end&&other.end>event.start);
}
function meetingList(day){
  const begin=+date(day).setHours(0,0,0,0);
  const finish=+shift(new Date(begin),1);
  const events=synced().filter(e=>e.start<finish && e.end>begin);
  entries.forEach((e,index)=>{
    if(e.kind!=="meeting" || e.date!==day)return;
    events.push({...e,index,start:+new Date(day+"T"+e.time),
      end:e.endTime?+new Date(day+"T"+e.endTime):null});
  });
  const time=ms=>{
    const d=new Date(ms);
    const label=pad(d.getHours())+":"+pad(d.getMinutes());
    return key(d)===day?label:label+"<small>"+fmt(d,false,{month:"short",day:"numeric"})+"</small>";
  };
  const occasions=events.filter(e=>e.allDay).map(e=>
    '<div class="occasionRow"><span>'+esc(e.title||"Untitled event")+'</span><small>'+esc(e.account)+'</small></div>'
  ).join("");
  meetingRows=events.filter(e=>!e.allDay).sort((a,b)=>a.start-b.start);
  const meetings=meetingRows.map((e,i)=>{
    const times=time(e.start)+(e.end && e.end!==e.start?"<span>"+time(e.end)+"</span>":"");
    return '<div class="eventCard '+meetingColor(e)+'" data-start="'+Number(e.start)+'" data-end="'+(Number(e.end)||"")+'">'+
      btn('<span class="eventTimes">'+times+'</span><span class="eventInfo"><small class="eventState"></small>'+
      '<strong>'+esc(e.title||"Untitled event")+'</strong><small>'+esc(e.account||"Local")+(e.room?" · "+roomMark(e):"")+(overlaps(e,meetingRows)?" · Overlap":"")+'</small>'+(cityTime(e)?'<small>'+cityTime(e)+'</small>':'')+'</span>',"details",i,"eventOpen","Meeting details")+
      (e.link?btn(e.conference?"Join ↗":"Open link ↗","join",i,"join","Open "+e.link.split("/")[2]):"")+
      (e.index!=null?btn("×","remove",e.index,"","Remove meeting"):"")+'</div>';
  }).join("");
  return (meetings?"<h4>Meetings</h4>"+meetings:"")+
    (occasions?"<h4>Calendar events · All day</h4>"+occasions:"") ||
    (remote.connector==="loading"?"":"<p>No meetings or events</p>");

}
function updateMeetingStates(now=Date.now()){
  for(const card of root.querySelectorAll(".eventCard")){
    const {start,end}=card.dataset;
    const past=end && now>=Number(end);
    const minutes=Math.round((Number(start)-now)/60000);
    let label="";
    if(start && !past && minutes<=10){
      if(minutes>0)label="Starts in "+minutes+" min";
      else if(minutes===0)label="Starting now";
      else if(minutes>=-5)label="Started "+(-minutes)+" min ago";
      else if(end)label="In progress";
    }
    card.classList.toggle("past",!!past);
    card.classList.toggle("highlight",!!label);
    card.querySelector(".eventState").textContent=label;
  }
}
function financeSummary(items){
  if(hidden)return "";
  return [...new Set(items.length?items.map(e=>e.currency):["EUR"])].map(currency=>{
  const relevant=items.filter(e=>e.currency===currency);
  const plus=relevant.reduce((n,e)=>n+Math.max(0,+e.amount),0);
  const minus=relevant.reduce((n,e)=>n+Math.max(0,-e.amount),0);
  return '<div class="cashflow">'+[["Income",plus],["Expenses",minus],["Net",plus-minus]].map(([label,n])=>
    '<div><small>'+label+' · '+esc(currency)+'</small>'+n.toLocaleString(undefined,{maximumFractionDigits:2})+'</div>').join("")+'</div>';
  }).join("");
}

// days: dates with Org entries, and whether all are done, for a host that sends the
// entries of one day at a time.
let orgTasks=[],orgFailed=false,orgDays={};
function orgUpdate(result){
  orgFailed=result.failed;orgDays=result.days||{};
  orgTasks=list(result.rows).map(t=>({...t,kind:"task"}));
  if(["agenda","calendar","clock","done"].includes(data.page)&&!root.querySelector("input:focus"))render();
}
const orgProjects=()=>data.orgEnabled?.projects||{};
const orgOwner=ws=>orgProjects()[ws]||ws;
const orgLabel=ws=>orgOwner(ws)===ws?ws:orgOwner(ws)+" › "+ws;
function orgButtons(){
  if(!data.orgEnabled)return "";
  const projects=Object.keys(orgProjects());
  return '<div class="row"><h4>Org</h4>'+(orgFailed?"Check Emacs":"" )+
    list(data.orgEnabled.workspaces).map(ws=>btn("+ "+esc(ws),"orgAdd",ws)).join("")+
    '</div>'+(projects.length?'<details class="orgProjects"><summary>Projects</summary>'+projects.map(ws=>btn("+ "+esc(orgLabel(ws)),"orgAdd",ws)).join("")+"</details>":"");
}
// The day of a new task. The browser's own picker cannot be styled, so this draws one.
let dateCursor=null;
function dateName(k){
  const near=["Today","Tomorrow"][[0,1].findIndex(n=>k===key(shift(new Date(),n)))];
  return near||fmt(date(k),jal,{weekday:"short",day:"numeric",month:"short",...(k.slice(0,4)===key(new Date()).slice(0,4)?{}:{year:"numeric"})});
}
function dateBox(k){
  return '<div class="dateBox"><input type="hidden" name="date" value="'+esc(k)+'"><button type="button" class="dateButton" data-action="dateOpen" data-value="" title="Choose a day" aria-haspopup="dialog" aria-expanded="false">'+icon("Calendar")+'<span>'+dateName(k)+'</span></button></div>';
}
function datePanel(chosen){
  const first=shift(dateCursor,1-day(dateCursor,jal)), start=shift(first,-((first.getDay()+(jal?1:0))%7)), today=key(new Date());
  const act=(label,a,v,cls="",title="")=>'<button type="button" class="'+cls+'" data-action="'+a+'" data-value="'+v+'" title="'+title+'">'+label+'</button>';
  return '<div class="dateHead"><strong>'+month(dateCursor)+'</strong>'+act("‹","dateMonth",-1,"","Previous month")+act("›","dateMonth",1,"","Next month")+'</div><div class="dateGrid">'+
    (jal?"Sat Sun Mon Tue Wed Thu Fri":"Sun Mon Tue Wed Thu Fri Sat").split(" ").map(x=>"<small>"+x.slice(0,2)+"</small>").join("")+
    Array.from({length:42},(_,i)=>{
      const d=shift(start,i),k=key(d);
      return act(day(d,jal)+"<small>"+day(d,!jal)+"</small>","datePick",k,(k===chosen?"active ":"")+(k===today?"now ":"")+(month(d)===month(dateCursor)?"":"dim"),fmt(d,jal,{dateStyle:"full"}));
    }).join("")+'</div><div class="dateQuick">'+[["Today",0],["Tomorrow",1],["Next week",7]].map(([l,n])=>act(l,"datePick",key(shift(new Date(),n)))).join("")+'</div>';
}
function dateDraw(focus){
  const box=root.querySelector(".dateBox"), chosen=box.querySelector("input").value;
  let panel=box.querySelector(".datePanel");
  if(!panel){
    panel=document.createElement("div");panel.className="datePanel";
    panel.setAttribute("role","dialog");panel.setAttribute("aria-label","Choose a day");
    box.append(panel);box.querySelector(".dateButton").setAttribute("aria-expanded","true");
  }
  panel.innerHTML=datePanel(chosen);
  if(focus)panel.querySelector('.dateGrid [data-value="'+focus+'"]')?.focus({preventScroll:true});
}
function dateClose(){
  const box=root.querySelector(".dateBox"), panel=box?.querySelector(".datePanel");
  if(!panel)return false;
  panel.remove();box.querySelector(".dateButton").setAttribute("aria-expanded","false");
  return true;
}
function dateAction(a,v){
  if(!["dateOpen","dateMonth","datePick"].includes(a))return false;
  const box=root.querySelector(".dateBox"), field=box.querySelector("input"), opener=box.querySelector(".dateButton");
  if(a==="dateOpen"){if(!dateClose()){dateCursor=date(field.value);dateDraw(field.value)}}
  else if(a==="dateMonth"){dateCursor=shift(shift(dateCursor,1-day(dateCursor,jal)),+v<0?-1:32);dateDraw()}
  else {field.value=v;opener.querySelector("span").textContent=dateName(v);dateClose();opener.focus({preventScroll:true})}
  return true;
}
// Arrows move by day and week, Page Up and Down by month, Escape closes.
function dateKey(e){
  const panel=root.querySelector(".datePanel");
  if(!panel)return false;
  if(e.key==="Escape"){e.preventDefault();dateClose();root.querySelector(".dateButton").focus({preventScroll:true});return true}
  const step={ArrowLeft:-1,ArrowRight:1,ArrowUp:-7,ArrowDown:7,PageUp:-30,PageDown:30}[e.key];
  if(step){
    const from=document.activeElement.closest(".dateGrid button")?.dataset.value||root.querySelector(".dateBox input").value, to=shift(date(from),step);
    e.preventDefault();dateCursor=to;dateDraw(key(to));
  }
  return !!panel.contains(document.activeElement);
}
// An unfinished task from an earlier day stays on today until it is ticked. It keeps
// its own date, so Org files and the day it was planned for are never rewritten.
const carried=(e,today=key(new Date()))=>e.kind==="task"&&!e.done&&!!e.date&&e.date<today;
const sinceNote=e=>carried(e)?"since "+fmt(date(e.date),false,{day:"numeric",month:"short"}):"";
function agenda(){
  const now=new Date(),today=key(now),limit=key(shift(now,30));
  const all=entries.filter(e=>e.kind==="task").concat(orgTasks);
  const tasks=all.filter(e=>!e.done)
    .sort((a,b)=>a.date.localeCompare(b.date));
  const bucket=(label,filter)=>{
    const group=tasks.filter(filter);
    return group.length?"<h4>"+label+" · "+group.length+"</h4>"+rows(group,true):"";
  };
  const other=entries.filter(e=>e.kind==="meeting"&&e.date!==today).sort((a,b)=>a.date.localeCompare(b.date));
  return entryForm("task",true)+orgButtons()+
    bucket("Today",e=>e.date&&e.date<=today)+connectorNote()+meetingList(today)+
    bucket("Next 30 days",e=>e.date>today&&e.date<=limit)+bucket("Undated",e=>!e.date)+
    bucket("Later",e=>e.date>limit)+(other.length?"<details><summary>Other local meetings</summary>"+rows(other,true)+"</details>":"")+(all.some(e=>e.done)?"<details><summary>Completed</summary>"+rows(all.filter(e=>e.done),true)+"</details>":"");
}
