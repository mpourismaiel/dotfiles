const root = document.querySelector("main");
// How often this page saved. A host may still answer from before the last time.
const edits = { save: 0, journal: 0 };
const send = (action, value) => {
  if (Object.hasOwn(edits, action)) edits[action]++;
  webkit.messageHandlers.pill.postMessage({ action, value });
};
// Names of networks, windows, meetings and files come from outside. Every one of them
// goes through esc, which is safe between tags and inside a quoted attribute.
const entities = { "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" };
const esc = (s) => String(s ?? "").replace(/[&<>"']/g, (c) => entities[c]);
// Pictures arrive as data. Anything else would make the page fetch an address.
const pic = (s) => (/^data:image\/(png|jpeg|gif|webp|svg\+xml)[;,]/i.test(s || "") ? esc(s) : "");
const list = (x) => (Array.isArray(x) ? x : []);
// label is HTML, so escape a name in it. The other parts are plain text.
const btn = (label, action, value = "", cls = "", title = "") =>
  `<button class="${esc(cls)}" data-action="${esc(action)}" data-value="${esc(value)}" title="${esc(title)}">${label}</button>`;
const go = (label, page, title = page) => btn(label, "open", page, "", title);
const pad = (n) => String(n).padStart(2, "0");
const key = (d) =>
  [d.getFullYear(), pad(d.getMonth() + 1), pad(d.getDate())].join("-");
const date = (s) => new Date(s + "T12:00:00");
function shift(d, n) {
  let x = new Date(d);
  x.setDate(d.getDate() + n);
  return x;
}
const fmt = (d, j, options) =>
  d.toLocaleDateString(j ? "en-US-u-ca-persian" : "en-GB", options);
const day = (d, j) => parseInt(fmt(d, j, { day: "numeric" }));
const month = (d) => fmt(d, jal, { month: "long", year: "numeric" });
const clock = () => journal.twelve ? new Date().toLocaleTimeString("en-US",{hour:"numeric",minute:"2-digit",hour12:true}).replace(/\s+([AP])M/,"$1") : new Date().toTimeString().slice(0, 5);
let data = {},
  entries = [],
  alerts = [],
  selected = key(new Date()),
  cursor = date(selected);
let jal = false,
  hidden = false,
  period = "Quarter",
  mode = "Register",
  category = 0;
const names = {home:"Dashboard",clock:"Clock & agenda",tray:"Tray",menu:"Tools",launcher:"Launcher",
  windows:"Windows",
  weather:"Weather",
  appearance:"Appearance",
  calendar: "Calendar",
  meeting: "Meeting",
  finance: "Finance",
  agenda: "Agenda",
  inbox: "Notifications",
  clipboard: "Clipboard",
  emoji: "Emoji picker",
  done: "Done",
};
function update(next) {
  let changed = data.page !== next.page;
  const previous = data;
  if(changed && next.page==="windows"){actionTarget=null;group=next.selectedApp||1;rowIndex=0;fitMark=""}
  if(changed&&next.page!=="tray"){trayView="";netAsk=""}
  if(changed){previewHour=null;barFocus=false}
  if(changed&&next.page==="inbox"){laterView=wantLater;inboxScope="All";focusOpen=false;unfolded.clear()}
  wantLater=false;
  if(changed&&!previous.private&&!next.private)viewLeft(previous.page);
  theme = next.theme==="sky" || next.theme==="auto" || Object.hasOwn(palettes,next.theme) ? next.theme : "own";
  look = Object.hasOwn(looks,next.look) ? next.look : "editorial";
  // A host that says it has seen fewer saves than were sent brings an older list.
  if(next.edits?.save<edits.save)next.entries=entries;
  if(next.edits?.journal<edits.journal)next.journal=journal;
  data = next;
  if(!changed && next.page==="windows")keepGroup(previous);
  journal=Array.isArray(next.journal)?{}:next.journal||{};
  paint();
  entries = list(data.entries);
  alerts = list(data.alerts);
  if (changed) { viewOpened(data.page); clipOpened(); }
  const words=changed?"":root.textContent;
  if(changed&&!reduced.matches&&next.layout==="capsules"&&previous.layout==="capsules"&&(previous.private||!next.private))leavePage();
  // The launcher draws its own rows. Drawing its page again would end a search or a menu.
  if(!changed && next.page==="inbox" && pressing && next.private===previous.private)waiting=true;
  else if (changed || next.page!=="launcher" && !root.querySelector("input:focus")) render();
  if(changed && previous.page==="meeting" && !data.private){
    if(next.page==="calendar")root.querySelector("aside").scrollTop=calendarScroll;
    viewedMeeting=null;
  }
  movePanel(next,previous);
  drawDock();
  Scenes.changed();
  // Only news on the page moves. The same words again stay still.
  if(!changed && !reduced.matches && words!==root.textContent && ["agenda","inbox","calendar","finance"].includes(next.page)){
    const target = root.querySelector("aside") || root.querySelector("section");
    target?.animate([{opacity:.65,transform:"translateY(6px)"},{opacity:1,transform:"none"}],{duration:380,easing:"ease-out"});
  }
}
function taskSaved(result){
  const form=root.querySelector("form[data-pending]");
  if(!form)return;
  delete form.dataset.pending;
  form.querySelectorAll("input,button").forEach(x=>x.disabled=false);
  if(result.failed)return;
  form.reset();form.querySelector("input").blur();
  orgUpdate(result);
  const heading=root.querySelector("form");
  if(heading)heading.insertAdjacentHTML("afterend","<small>Saved to "+esc(result.ws)+"</small>");
}
function paintRange(slider){
  const min=Number(slider.min||0), max=Number(slider.max||100);
  const fraction=max>min?(slider.valueAsNumber-min)/(max-min):0;
  slider.style.setProperty("--level",Math.round(100000*Math.max(0,Math.min(1,fraction)))/1000+"%");
}
// A press on a card in the Inbox ends on the button it began on, so news waits until after the
// click. Those buttons hold the ids of their alerts: what was pressed is what is sent. Dismiss all
// holds none and clears what the host has, so there news is drawn at once and ends the press.
let pressing=false,waiting=false;
function released(){
  if(!pressing)return;
  pressing=false;
  if(waiting)setTimeout(()=>{if(!pressing){waiting=false;render()}});
}
root.addEventListener("pointerdown",e=>{pressing=!!e.target.closest(".notice")});
for(const end of ["pointerup","pointercancel","blur"])addEventListener(end,released);
addEventListener("pointermove",e=>{if(!e.buttons)released()});
// Drawing again replaces the whole page. Stay at the same place and keep lists open,
// unless it now shows something else, such as another day.
let drawn="",asked="",toolFresh=false,inboxDrawn={};
function render(){
  const view=[data.page,data.private,selected,tool,laterView,inboxScope,data.page==="windows"&&group].join(), again=view===drawn;
  const boxes=()=>[...root.querySelectorAll("section,section aside")], lists=()=>[...root.querySelectorAll("section details")];
  const name=d=>d.querySelector("summary")?.textContent;
  const stays=root.className===data.page, places=again?boxes().map(b=>b.scrollTop):[], open=again?lists().filter(d=>d.open).map(name):[];
  const at=again&&data.page==="inbox"&&root.querySelector("button:focus-visible")?.dataset;
  drawn=view;
  draw();
  // The keys stay on their button.
  if(at&&!root.contains(document.activeElement))[...root.querySelectorAll("button")].find(b=>b.dataset.action===at.action&&b.dataset.value===at.value)?.focus({preventScroll:true});
  if(stays)refitWindows();
  if(!again)return;
  lists().forEach(d=>{if(open.includes(name(d)))d.open=true});
  boxes().forEach((b,i)=>{if(places[i])b.scrollTo({top:places[i],behavior:"instant"})});
}
function draw() {
  const p = data.page;
  root.className = p;
  if(p==="tools"&&pendingTool){tool=pendingTool;pendingTool="";toolFresh=true}
  const title=p==="tools"?toolName():names[p];
  if (p === "idle") {
    const soon = entries.concat(synced().filter(e=>!e.allDay))
      .filter((e) => e.kind === "meeting")
      .map((e) =>
        Math.ceil((new Date(e.date + "T" + e.time) - Date.now()) / 60000),
      )
      .filter((n) => n >= 0 && n <= 10)
      .sort((a, b) => a - b)[0];
    root.innerHTML =
      go(clock(), "home", "Open dashboard") +
      go(
        recordTime() ? "● " + recordTime() : data.private ? "Private" : data.focus?.kind ? "☾ Focus" : soon != null
          ? "◷ " + soon + " min"
          : alerts.length
            ? "◉ " + alerts.length
            : fmt(new Date(), false, { weekday: "short", day: "numeric" }),
        "home",
        "Open dashboard",
      );
  } else if (p === "home") look==="classic"?classicHome():dashboard();
  else {
    const head =
      "<header>" +
      (data.layout==="capsules"&&p!=="meeting"?(menuPages.includes(p)?go("‹ Tools","menu"):'<span class="pageTitle">'+(p==="inbox"?(laterView?"Later":"Inbox"):names[p])+'</span>'):p==="meeting"?go("‹ "+names[meetingOrigin],meetingOrigin):p==="tools"?go("‹ Tools","menu"):go("‹ " + clock(), "home", "Back")) +
      btn((data.layout==="capsules"&&!menuPages.includes(p)&&p!=="meeting"?"":title+"　")+"×", "open", "idle","","Close") +
      "</header>";
    // The same Inbox again, as when a window only changed its title, stays as it is: its buttons
    // keep the pointer and the keys.
    const body=p==="inbox"&&!data.private?notificationPanel()+accountsPanel("mail"):"";
    if(body&&inboxDrawn.html===head+body&&inboxDrawn.section.isConnected)return;
    root.innerHTML=head+"<section></section>";
    const section = root.querySelector("section");
    if(data.private && !["appearance","emoji","menu","tray","launcher"].includes(p)){
      section.innerHTML='<div class="privacySheet">'+icon("Shield")+'<h2>Presentation privacy</h2>Details hidden while sharing.<br>'+go("Back to dashboard","home")+'</div>';
      return;
    }
    if(p==="calendar"&&HOST.calendarView){ // Ask for what this month and day hold.
      const from=shift(cursor,-45), want={day:selected,from:key(from),to:key(shift(from,90))};
      if(asked!==JSON.stringify(want)){asked=JSON.stringify(want);send("calendarView",want)}
    }
    if (p === "calendar" || p === "finance") {section.innerHTML = calendar(p);updateMeetingStates();}
    if(p==="tools"){if(toolFresh){toolFresh=false;toolOpened(tool)}section.innerHTML=toolsPanel();setupBoard();setupGame()}
    if(p==="clock"){section.innerHTML=clockPage();updateMeetingStates()}
    if(p==="tray"){section.innerHTML=trayPage();if(trayOpened!==data){trayOpened=data;trayRefresh()}}
    if(p==="menu")section.innerHTML=menuPage();
    if(p==="launcher"){section.innerHTML=launcherPage();launcherOpen()}
    if (p === "windows") section.innerHTML=windowPanel();
    if (p === "meeting") section.innerHTML=meetingDetail();
    if (p === "weather") section.innerHTML = weatherPage();
    if(p==="appearance"){section.innerHTML=appearance();const shelf=root.querySelector(".shelfList");if(shelf){shelf.scrollTop=shelfTop;shelf.onscroll=()=>shelfTop=shelf.scrollTop}paintThumbs()}
    if (p === "agenda"){section.innerHTML=agenda();updateMeetingStates();}
    if(p==="inbox"){section.innerHTML=body;inboxDrawn={html:head+body,section}}
    if (p === "clipboard"){section.innerHTML=clipboardPage();clipDraw()}
    if (p === "emoji") section.innerHTML = emoji();
    if (p === "done") summary(section);
    section.querySelectorAll('input[type="range"]').forEach(paintRange);
  }
}
const symbols = {
  Appearance:"M12 2a10 10 0 1 0 0 20c4 0 1-4 3-6s7 1 7-5c0-5-5-9-10-9ZM7 11h.5M10 7h.5M15 7h.5M18 11h.5",
  Tools:"M4 6h16M4 12h16M4 18h16",
  Focus:"M20 15.5A9 9 0 0 1 8.5 4 9 9 0 1 0 20 15.5Z",
  Shield: "M12 2l9 4v6q0 6-9 10-9-4-9-10V6zM8 12l3 3 5-6",
  Windows:"M8 7V5q0-2 2-2h9q2 0 2 2v8q0 2-2 2h-2M5 8h9q2 0 2 2v9q0 2-2 2H5q-2 0-2-2v-9q0-2 2-2Z",
  Clock:"M12 3a9 9 0 1 1 0 18 9 9 0 1 1 0-18M12 7v5l3 2",
  Later:"M5 5q0-2 2-2h10q2 0 2 2v16l-7-5-7 5Z",
  Tray:"M3 7h4m5 0h9M3 17h9m5 0h4M7 7a2.5 2.5 0 1 0 5 0 2.5 2.5 0 1 0-5 0M12 17a2.5 2.5 0 1 0 5 0 2.5 2.5 0 1 0-5 0",
  Pin:"M9 3h6v6l3 4v2H6v-2l3-4zM12 15v6",
  Search:"M17 17l5 5M3 11a8 8 0 1 1 16 0 8 8 0 0 1-16 0",
  Games:"M8 6h8c4 0 5 5 6 11 0 3-3 4-5 1l-2-3H9l-2 3c-2 3-5 2-5-1C3 11 4 6 8 6ZM6 10h4m-2-2v4m7-1h.1m2-2h.1",
  Mail:"M3 13 6 4h12l3 9v6H3zM3 13h5l2 3h4l2-3h5",
  Brightness:"M7 12a5 5 0 1 0 10 0 5 5 0 1 0-10 0M12 2v2M12 20v2M2 12h2m16 0h2M5 5l1 1m12 12 1 1M5 19l1-1M18 6l1-1",
  Weather:"M6 18a4 4 0 1 1 0-8 6 6 0 0 1 12 0 4 4 0 1 1 0 8z",
  Agenda: "M5 6l2 2 4-5M13 6h7M5 16l2 2 4-5M13 16h7",
  Calendar: "M3 5h18v16H3zM3 10h18M8 3v5M16 3v5",
  Finance: "M3 6h18v14H3zM3 6l14-3v3M21 11h-6v4h6",
  Done: "M4 20V11M11 20V4M18 20v-6",
  Emoji: "M22 12a10 10 0 1 1-20 0 10 10 0 1 1 20 0M8 9h.1M16 9h.1M8 15q4 5 8 0",
  Star: "M12 3l2.7 5.8 6.3.8-4.6 4.4 1.2 6.3-5.6-3.1-5.6 3.1 1.2-6.3L3 9.6l6.3-.8z",
  Start: "M13 4h7v7M20 4l-9 9M17 14v6H4V7h6",
  Launcher: "M3 3h7v7H3zM14 3h7v7h-7zM3 14h7v7H3zM14 14h7v7h-7z",
  Capture: "M3 9V3h6m6 0h6v6m0 6v6h-6m-6 0H3v-6M7 7h10v10H7Z",
  Cast: "M3 8V5h18v14h-8M3 12a7 7 0 0 1 7 7M3 16a3 3 0 0 1 3 3M3 19h.1",
  WiFi: "M2 9q10-9 20 0M5 13q7-7 14 0M9 17q3-3 6 0M12 20h.1",
  Bluetooth: "M6 6l12 12-6 4V2l6 4L6 18",
  Sound: "M3 9h4l5-5v16l-5-5H3zM16 8q4 4 0 8M19 5q7 7 0 14",
  Clipboard: "M8 5H4v16h16V5h-4M8 3h8v5H8zM8 12h8M8 16h5",
  Inbox: "M3 17q3-2 3-8a6 6 0 0 1 12 0q0 6 3 8zM10 20q2 3 4 0",
};
// What the battery is doing, in words. Plugged in is not the same as charging: a weak charger
// can leave a busy Mac draining the battery while macOS says it is not charging.
function batteryStatus(state) {
  if(state?.charging)return "Charging";
  if(state?.full)return "Charged";
  if(state?.source==="AC Power")return state.draining?"Plugged in, still draining":"Plugged in, not charging";
  return state?.source||"";
}
function paintBattery(state) {
  const button=root.querySelector('button[data-value="battery"]');
  if(!button)return;
  data.battery=state;
  const level=typeof state==="number"?state:state?.level;
  const known=Number.isFinite(level)&&level>=0;
  const percent=known?Math.min(100,level):0;
  const charging=known&&!!state?.charging;
  const fill=button.querySelector(".charge");
  fill.style.width=(18*percent/100)+"px";
  // The icon says it: a green gauge with a bolt while charging, an amber one when plugged in
  // and not charging, a plain one on battery. Words are in the tooltip.
  const plugged=known&&!charging&&state?.source==="AC Power"&&!state?.full;
  const bolt=button.querySelector(".bolt");
  fill.style.fill=charging?"#65d884":plugged?"#f2b84b":percent<=20?"#ff625a":"currentColor";
  bolt.style.display=charging||plugged?"":"none";
  bolt.style.fill="#fff";
  bolt.style.stroke="#1b1b1b";
  bolt.style.strokeWidth="1.3";
  bolt.style.transformBox="fill-box";
  bolt.style.transformOrigin="center";
  bolt.style.transform="scale(1.25)";
  button.dataset.power=charging?"charging":plugged?"plugged":"";
  const status=batteryStatus(state);
  const text=known?Math.round(percent)+"%"+(status?" · "+status:""):"Unavailable";
  button.title="Battery "+text;
  button.setAttribute("aria-label",button.title);
  if(quickKey==="battery")quickStatus({kind:"battery",text});
}
function icon(name) {
  if(name==="Battery")return '<svg class="batteryGauge" aria-hidden="true" viewBox="0 0 26 22">'+
    '<rect x="1" y="5" width="22" height="12" rx="3" stroke-width="1.25" opacity=".82"/>'+
    '<path d="M25 9.5v3" stroke-width="1.6"/>'+
    '<rect class="charge" x="3" y="7" height="8" rx="1.3" stroke="none"/>'+
    '<path class="bolt" d="M13.6 3.5 7.9 12h3.7l-1.3 6.5 6-9h-4z" fill="currentColor" stroke="var(--bg)" stroke-width="1.1"/></svg>';
  return '<svg data-i="'+name+'" viewBox="0 0 24 24"><path d="' + symbols[name] + '"/></svg>';
}
let barFocus=false,shelfTop=0,trayOpened=null;
let laterView=false,wantLater=false,inboxScope="All",focusOpen=false,focusMinutes=25;
function focusTick(state){
 data.focus=state;
 const button=root.querySelector('[data-action="focusOpen"]');
 if(button)button.textContent=focusLabel();
 const moon=root.querySelector('[data-action=barFocus]');
 if(moon){
   moon.classList.toggle("active",!!state.kind||barFocus);
   moon.title="Focus · "+(state.kind?focusLabel():"Off");
   if(barFocus)drawFocusBar();
 }
}
function focusLabel(){
 const f=data.focus||{};
 const name=({quiet:"Quiet",meetings:"Meetings only",workspace:"This desktop"})[f.kind];
 return "☾ "+(name||"Focus")+(f.ends?" · "+Math.max(0,Math.ceil((f.ends-Date.now()/1000)/60))+"m":"");
}
function focusPanel(){
 const f=data.focus||{};
 return '<div class="noticeNav">'+btn(focusLabel(),"focusOpen","",f.kind||focusOpen?"active":"")+
   (f.kind?btn("End","focusSet","off"):"")+
   '<i></i>'+["All",...list(data.contexts).map(c=>c.account)].map(c=>btn(esc(c),"inboxScope",c,c===inboxScope?"active":"")).join("")+'</div>'+
   (focusOpen?'<div class="focusPanel"><small>Focus duration</small><div class="noticeNav">'+[25,50,90,0].map(n=>btn(n?n+" min":"Until ended","duration",n,n===focusMinutes?"active":"")).join("")+
   '</div><small>Start a session</small><div class="noticeNav">'+btn("Quiet","focusSet","quiet")+(can("focusModes")?btn("Meetings only","focusSet","meetings"):"")+
   (data.context?btn("Follow desktop","focusSet","workspace"):"")+'</div><p>Filters Pill banners only. Messages stay in Inbox.'+(data.context?' Follow desktop allows alerts assigned to the current workspace.':'')+'</p></div>':"");
}
function updateAlerts(value){alerts=list(value)}
// Apps put invisible direction marks in names. They would split one chat in two.
const plain=s=>String(s||"").replace(/[\u200e\u200f\u202a-\u202e\u2066-\u2069]/g,"").trim();
const unfolded=new Set(),shownChats=3;
// One group per app, one chat per title in it. Newest first, as the alerts are.
function alertGroups(rows){
 const groups=new Map();
 rows.forEach(a=>{
   const own=!a.app||a.app==="Pill", kind=({meeting:["Meetings","Calendar"],tasks:["Tasks","Agenda"],finance:["Finance","Finance"],habits:["Habits","Habits"]})[a.kind]||["Pill","Launcher"];
   const name=own?kind[0]:plain(a.app), id=(own?"Pill ":"app ")+name, title=plain(a.title);
   if(!groups.has(id))groups.set(id,{id,name,art:own?null:data.alertIcons?.[a.app],symbol:own?kind[1]:null,items:[],chats:new Map()});
   const g=groups.get(id);g.items.push(a);
   if(!g.chats.has(title))g.chats.set(title,{id:id+"\n"+title,title,items:[]});
   g.chats.get(title).items.push(a);
 });
 return [...groups.values()];
}
const packed=value=>encodeURIComponent(JSON.stringify(value));
function alertTools(items){
 const ids=packed(items.map(a=>a.id)), all=items.length>1?" all "+items.length:"";
 return '<span class="triage">'+(laterView?btn("×","forgetAlert",ids,"","Remove"+all):btn("Later","saveAlert",ids,"","Save"+all+" for later")+btn("×","dismiss",ids,"","Dismiss"+all))+'</span>';
}
function groupCard(g){
 const chats=[...g.chats.values()], all=unfolded.has(g.id), rest=chats.length-shownChats;
 // One hidden chat takes as much room as the button that would show it.
 const some=rest>1&&!all?chats.slice(0,shownChats):chats;
 return '<article class="notice"><div class="app"><span class="source">'+(pic(g.art)?'<img alt="" src="'+pic(g.art)+'">':g.symbol?icon(g.symbol):esc(g.name.slice(0,1)))+'</span><small>'+esc(g.name)+'</small>'+
   (g.items.length>1?'<b class="count">'+g.items.length+'</b>':"")+'<i></i>'+(chats.length>1?alertTools(g.items):"")+'</div>'+
   some.map(chatRow).join("")+(rest>1?btn(all?"Show less":rest+" more","unfold",packed(g.id),"more"):"")+'</article>';
}
function chatRow(c){
 const [last]=c.items, many=c.items.length>1, open=many&&unfolded.has(c.id), opens=last.opens;
 const words='<strong>'+esc(c.title)+'</strong>'+(open||!last.text?"":'<span class="message">'+esc(last.text)+'</span>');
 return '<div class="chat"><div class="line">'+
   (opens==="Open"?btn(words,"openAlert",packed(c.items.map(a=>a.id)),"words","Open"):'<div class="words">'+words+'</div>')+
   (many?btn(c.items.length+(open?" ⌃":" ⌄"),"unfold",packed(c.id),"count",open?"Show the latest only":"Show all "+c.items.length):"")+
   (opens&&opens!=="Open"?btn(esc(opens),"openAlert",packed([last.id]),"opens"):"")+
   '<span class="end"><time>'+(last.at?clipWhen(last.at):"")+'</time>'+alertTools(c.items)+'</span></div>'+
   (open?c.items.map(a=>'<div class="line past"><span class="message">'+esc(a.text||a.title)+'</span><span class="end"><time>'+(a.at?clipWhen(a.at):"")+'</time>'+alertTools([a])+'</span></div>').join(""):"")+'</div>';
}
function notificationPanel(){
 const routes=data.routes||{};
 const matches=a=>{
   const label=routes[a.app]||a.account;
   return inboxScope==="All"||!label||label==="All"||label===inboxScope;
 };
 const saved=list(data.later).filter(matches),current=alerts.filter(matches);
 const rows=laterView?saved:current;
 const apps=[...new Set([...Object.keys(routes),...alerts.map(a=>a.app).filter(x=>x&&x!=="Pill")])];
 return focusPanel()+'<div class="row">'+btn("Inbox · "+current.length,"alertView","now",laterView?"":"active")+
   btn("Later · "+saved.length,"alertView","later",laterView?"active":"")+
   (laterView?"":btn("Dismiss all","dismiss",0))+'</div>'+
   (alertGroups(rows).map(groupCard).join("")||
   "<p>"+(laterView?"No saved notifications.":"No new alerts in this filter.")+"</p>")+
   (!can("routes")?btn("Replies and actions","native","inbox","quiet","Open the full list"):'<details><summary>Assign apps to workspaces</summary>'+apps.map(app=>'<div class="row">'+esc(app)+
   ["All",...list(data.contexts).map(c=>c.account)].map(label=>btn(esc(label),"routeAlert",encodeURIComponent(JSON.stringify({app,label})),(routes[app]||"All")===label?"active":"")).join("")+"</div>").join("")+"</details>");
}
function drawFocusBar(){
 const footer=root.querySelector("footer");
 if(!footer)return;
 const active=data.focus?.kind;
 footer.className="focusBar";
 footer.innerHTML=(active?'<span>'+focusLabel()+'</span>'+btn("End","focusSet","off","active"):
   [25,50,90,0].map(n=>btn(n?n+"m":"Until ended","duration",n,n===focusMinutes?"active":"")).join("")+
   '<em></em>'+btn("Quiet","focusSet","quiet")+(can("focusModes")?btn("Meetings only","focusSet","meetings"):"")+
   (data.context?btn("Follow desktop","focusSet","workspace"):""))+
   btn("×","barFocus","","","Close Focus controls");
}
// Classic: the old dashboard with everything the capsules can do.
function classicHome(){
  quickKey=lastQuick="";
  const next=data.private?null:synced().filter(e=>!e.allDay&&e.end>Date.now()).concat(entries.filter(e=>e.kind==="meeting"&&e.time&&+new Date(e.date+"T"+(e.endTime||e.time))>Date.now()).map(e=>({...e,start:+new Date(e.date+"T"+e.time)})))
    .filter(e=>e.start<+shift(new Date(),1)).sort((a,b)=>a.start-b.start)[0];
  meetingRows=next?[next]:[];
  const mins=next&&Math.round((next.start-Date.now())/60000), when=next&&(mins>60?new Date(next.start).toTimeString().slice(0,5):mins>0?"In "+mins+" min":"Now");
  const saved=data.private?0:list(data.later).length, left=entries.filter(e=>e.kind==="task").concat(orgTasks).filter(e=>!e.done&&e.date<=key(new Date())).length;
  const tool=(glyph,label,page,count="")=>!shown(page)?"":btn(icon(glyph)+"<span>"+label+"</span>"+(count?"<sup>"+count+"</sup>":""),"open",page,"",label);
  const mini=(glyph,action,value,title,on)=>btn(icon(glyph),action,value,on?"active":"",title);
  root.innerHTML='<div class="row">'+go('<b>'+clock()+'</b><small>'+fmt(new Date(),false,{weekday:"long",day:"numeric",month:"short"})+'</small>',"clock","Clock and agenda")+
      '<div>'+data.apps.slice(0,4).map((a,i)=>btn(pic(data.icons[i])?'<img alt="" src="'+pic(data.icons[i])+'">':esc(a[0]),"launch",i+1,"app s"+data.running[i],a)).join("")+'</div></div>'+
    '<div class="today"><div class="card">'+(next?btn('<small>'+when+' · '+esc(next.account||"Local")+(next.room?" · "+roomMark(next):"")+'</small><strong>'+esc(next.title||"Untitled event")+'</strong>',"details",0,"","Meeting details")+(next.link?btn(next.conference?"Join":"Open","join",0,"joinNow"):""):
        btn('<small>'+(connectorNote()&&remote.connector==="loading"?"Calendars are syncing":"Today")+'</small><strong>'+(data.private?"Private":"Nothing else in the next day")+'</strong>',"open","agenda"))+'</div>'+
      btn('<small>Tasks</small><strong>'+(data.private?"Private":left?left+" due":"All done")+'</strong>',"open","agenda","card")+
      btn('<span class="horizon"></span><span><small>Weather</small><strong class="temperature"></strong></span>',"open","weather","card skyCard","Weather")+'</div>'+
    '<nav class="keys">'+tool("Search","Apps","launcher")+tool("Windows","Windows","windows")+tool("Agenda","Agenda","agenda")+tool("Calendar","Calendar","calendar")+tool("Finance","Finance","finance")+tool("Done","Done","done")+
      tool("Inbox","Inbox","inbox",alerts.length)+btn(icon("Later")+"<span>Later</span>"+(saved?"<sup>"+saved+"</sup>":""),"dock","later","","Later")+tool("Tray","Tray","tray")+tool("Launcher","Tools","menu")+'</nav>'+
    '<footer>'+list(data.spaces).slice(0,12).map((id,i)=>btn("","space",id,id===data.focused?"space current":"space","Desktop "+(i+1))).join("")+
      '<div id="quick" aria-live="polite"></div>'+mini("Capture","capture","","Capture")+mini("Clipboard","open","clipboard","Clipboard")+mini("Emoji","open","emoji","Emoji")+
      mini("Focus","barFocus","","Focus · "+(data.focus?.kind?focusLabel():"Off"),barFocus||data.focus?.kind)+mini("Shield","presentation","","Presentation privacy · "+(data.private?"On":"Off"),data.private)+
      ["WiFi","Bluetooth","Battery","Sound"].map(n=>mini(n,/^(WiFi|Bluetooth)$/.test(n)?"net":"settings",n.toLowerCase(),n)).join("")+mini("Appearance","open","appearance","Appearance")+'</footer>';
  if(barFocus)drawFocusBar();else{quickKey="sound";requestQuick("sound")}
  paintBattery(data.battery);drawSky();
}
function dashboard() {
  quickKey=lastQuick="";
  const shortcuts = ["Windows", "Clock", "Agenda", "Calendar", "Finance", "Done", "Emoji", "Appearance", "Tools"]
    .filter(shown)
    .map((n) => go(icon(n), n==="Tools" ? "menu" : n.toLowerCase(), n))
    .join("");
  const controls = ["WiFi", "Bluetooth", "Battery", "Sound"]
    .map((n) =>
      btn(
        icon(n),
        /^(WiFi|Bluetooth)$/.test(n)?"net":"settings",
        n.toLowerCase(),
        "",
        n +
          (n === "Sound"
              ? " " + Math.round(data.volume) + "% · Scroll to adjust"
              : ""),
      ),
    )
    .join("");
  root.innerHTML =
    '<div class="row">' +
    go(
      "<b>" +
        clock() +
        "</b><small>" +
        fmt(new Date(), false, {
          weekday: "short",
          day: "numeric",
          month: "short",
        }) +
        "</small>",
      "calendar",
      "Calendar",
    ) +
    "<div>" +
    data.apps
      .slice(0, 4)
      .map((a, i) =>
        btn(
          pic(data.icons[i]) ? '<img alt="" src="' + pic(data.icons[i]) + '">' : esc(a[0]),
          "launch",
          i + 1,
          "app s" + data.running[i],
          a,
        ),
      )
      .join("") +
    "</div></div>" +
    "<nav>" + list(data.spaces).slice(0,12).map((id,i)=>btn("", "space",id,id===data.focused?"space current":"space","Desktop "+(i+1))).join("") +
    shortcuts + btn(icon("Focus"),"barFocus","",barFocus||data.focus?.kind?"active":"","Focus · "+(data.focus?.kind?focusLabel():"Off")) +
    btn(icon("Shield"),"presentation","",data.private?"active":"","Presentation privacy · "+(data.private?"On":"Off")) +
    "<hr></nav><footer>" +
    btn(icon("Launcher"), "open", "launcher", "accent", "Launcher") +
    '<div id="quick" aria-live="polite"></div>' +
    btn(icon("Capture"), "capture", "", "", "Capture") +
    controls +
    go(icon("Clipboard"), "clipboard") +
    go(
      icon("Inbox") + (alerts.length ? "<sup>" + alerts.length + "</sup>" : ""),
      "inbox",
    ) +
    "</footer>" + btn('<span class="horizon"></span><span class="temperature"></span>',"open","weather","skyButton","Weather");
  if(barFocus)drawFocusBar();
  paintBattery(data.battery);
  drawSky();
}
function entryForm(kind, withDate = false) {
  return (
    '<form class="row"><input name="title" required maxlength="120" placeholder="' +
    (kind === "finance" ? "Description" : "Add task or meeting") +
    '">' +
    (withDate
      ? dateBox(selected)
      : "") +
    (kind === "finance"
      ? '<input name="amount" type="number" step="any" required placeholder="± Amount"><select name="currency"><option>EUR</option><option>USD</option><option>GBP</option><option>IRT</option></select>'
      : '<input type="time" name="time" aria-label="Start time" title="Meeting start"><input type="time" name="endTime" title="Meeting end (optional)" aria-label="End time">') +
    (kind==="finance"&&mode==="Plans"?'<button title="Save plan">Save plan</button></form>':'<button title="Add">＋</button></form>')
  );
}
function rows(items, dates = false) {
  return (
    items
      .map((e) => {
        if(e.ws){
          const i=orgTasks.indexOf(e);
          return '<div class="entry">'+btn(e.done?"☑":"☐","orgToggle",i)+
            btn(esc(e.title),"orgOpen",i,"orgTitle","Open in Emacs")+"<em>"+esc(orgLabel(e.ws))+(carried(e)?" · "+sinceNote(e):dates&&e.date?" · "+esc(e.date):"")+"</em></div>";
        }
        const i = entries.indexOf(e);
        return (
          '<div class="entry">' +
          (e.kind === "task" ? btn(e.done ? "☑" : "☐", "tick", i) : "") +
          "<span>" +
          (dates&&!carried(e) ? esc(e.date) + " · " : "") +
          esc(e.title) +
          "</span><em>" +
          (e.kind === "finance"
            ? hidden
              ? "•••"
              : Number(e.amount).toLocaleString() + " " + esc(e.currency)
            : carried(e) ? sinceNote(e) : e.time ? esc(e.time+(e.endTime?" – "+e.endTime:"")) : "") +
          "</em>" +
          btn("×", "remove", i, "", "Remove") +
          "</div>"
        );
      })
      .join("") || "<p>No entries</p>"
  );
}
function calendarLegend(){
  return '<div class="legend">'+list(remote.labels).map((l,i)=>'<span><i class="source'+(i%4)+'"></i>'+esc(l)+'</span>').join("")+
    '<span><i class="task"></i>Task</span><span><i class="occasion"></i>All day</span></div>';
}
function calendar(p) {
  const fin = p === "finance",
    first = shift(cursor, 1 - day(cursor, jal)),
    start = shift(first, -((first.getDay() + (jal ? 1 : 0)) % 7));
  const relevant=fin ? entries.filter(e=>e.kind==="finance") : entries.filter(e=>e.kind!=="finance").concat(orgTasks,synced());
  let grid = (
    jal ? "Sat Sun Mon Tue Wed Thu Fri" : "Sun Mon Tue Wed Thu Fri Sat"
  )
    .split(" ")
    .map((x) => "<small>" + x + "</small>")
    .join("");
  for (let i = 0; i < 42; i++) {
    const d = shift(start, i),
      k = key(d);
    const midnight=+new Date(d).setHours(0,0,0,0), nextDay=+shift(new Date(midnight),1);
    const tasks=relevant.filter(e=>e.kind==="task"&&e.date===k);
    const marks = [
      ...new Set(
        relevant
          .filter(e=>e.start!=null ? e.start<nextDay && e.end>midnight : e.date===k)
           .map(e=>e.kind==="task"&&tasks.every(t=>t.done)?"complete":e.kind==="meeting"?"meeting "+meetingColor(e):e.kind),
      ),
      ...(fin||tasks.length||!(k in orgDays)?[]:[orgDays[k]?"complete":"task"]),
    ]
      .map((x) => '<i class="' + x + '"></i>')
      .join("");
    grid += btn(
      day(d, jal) +
        "<small>" +
        day(d, !jal) +
        "</small><div>" +
        marks + (fin&&planned(k).length?'<i class="planned"></i>':"")+
        "</div>",
      "select",
      k,
      k === selected ? "selected" : month(d) !== month(cursor) ? "dim" : "",
    );
  }
  const daily = entries.concat(orgTasks).filter((e) => e.date === selected || (selected === key(new Date()) && carried(e)));
  let side =
    "<h2>" +
    fmt(date(selected), jal, { dateStyle: "full" }) +
    "</h2>" +
    fmt(date(selected), !jal, { dateStyle: "long" });
  if (fin) {
    side +=
      "<nav>" +
      ["Register", "Forecast", "Balances","Plans"]
        .map((x) => btn(x, "mode", x, x === mode ? "active" : ""))
        .join("") +
      "</nav>";
    const all = entries.filter((e) => e.kind === "finance");
    if(mode==="Plans")side+=entryForm("finance")+plansPanel();
    else if (mode === "Balances") {
      const totals = {};
      all
        .filter((e) => e.date <= selected)
        .forEach(
          (e) =>
            (totals[e.currency] = (totals[e.currency] || 0) + Number(e.amount)),
        );
      side +=
        Object.entries(totals)
          .map(
            ([c, n]) =>
              "<h2>" +
              esc(c) +
              " " +
              (hidden ? "•••" : n.toLocaleString()) +
              "</h2>",
          )
          .join("") || "<p>No entries</p>";
    } else {
      const projection={};
      if(mode==="Forecast")for(let i=0;i<31;i++){
        const d=key(shift(date(selected),i));
        for(const x of [...planned(d),...all.filter(e=>e.date===d)])
          projection[x.currency]=(projection[x.currency]||0)+Number(x.amount);
        for(const plan of planned(d))side+=btn(esc(d+" · "+plan.title+" · "+plan.amount+" "+plan.currency),"select",d);
      }
      if(mode==="Forecast")side+='<h4>31-day net flow</h4>'+Object.entries(projection).map(([c,n])=>esc(c)+" "+n.toLocaleString()).join(" · ");
      side +=
        entryForm("finance") +
        rows(
          all.filter((e) =>
            mode === "Register" ? e.date === selected : e.date > selected,
          ),
          mode === "Forecast",
        );
    }
  } else {
    side +=
      "<h4>Agenda</h4>" +
      entryForm("task") +
      orgButtons()+rows(daily.filter((e) => e.kind === "task")) +
      meetingList(selected) +
      accountsPanel("calendar");
  }
  return (
    '<div class="row"><h2>' +
    month(cursor) +
    "</h2>" + (fin ? "" : calendarLegend()) + "<div>" +
    btn("←", "month", -1) +
    btn("→", "month", 1) +
    btn("⇄", "swap", "", "active", "Switch calendar") +
    btn(hidden ? "Show" : "Hide", "privacy") +
    btn("Today", "today") +
    '</div></div>' +
    (fin?financeSummary(relevant.filter(e=>month(date(e.date))===month(cursor))):"")+
    '<div class="split"><div class="grid">' +
    grid +
    "</div><aside>" +
    (hidden ? "<h2>Details hidden</h2>" : side) +
    "</aside></div>"
  );
}

function emoji() {
  const sets = [
    "😀😃😄😁😆😅😂🤣😊😇🙂🙃😉😌😍🥰😘😋😎🥳🤓🤩😏😐😬🤔😴😭😱😡🤯🥹🫠🫡🤗🤫",
    "👍👎👏🙌🤝🙏✌👌🤞👋🤘💪🫶✋👀✍🧠🫀",
    "🔥✨💥🌈🌟🌙☀🌊🍀🌱🌵🌷🌻🐶🐱🐰🦊🐼",
    "❤💜💙🧡💚💛✅❌💯🎉🎯🚀💡📌🔒🔔⚡💻",
  ];
  return (
    "<nav>" +
    ["Faces", "Hands", "Nature", "Symbols"]
      .map((n, i) => btn(n, "category", i, category === i ? "active" : ""))
      .join("") +
    '</nav><div class="emojis">' +
    Array.from(sets[category])
      .map((c) => btn(c, "emoji", c))
      .join("") +
    "</div><p>Choose an emoji to copy it.</p>"
  );
}
let scope="All",forceReport=false;
function included(ws){return scope==="All"||scope===orgOwner(ws)}
function meetingHours(since){
  const local=entries.filter(e=>e.kind==="meeting"&&e.endTime).map(e=>({
    start:+new Date(e.date+"T"+e.time),end:+new Date(e.date+"T"+e.endTime),account:e.account}));
  const slots=synced().concat(local).filter(e=>included(e.account)&&!e.allDay&&e.end<=Date.now()&&e.end>since&&e.end>e.start).sort((a,b)=>a.start-b.start);
  let total=0,last=since;
  for(const e of slots){total+=Math.max(0,e.end-Math.max(last,e.start));last=Math.max(last,e.end)}
  return (total/3600000).toFixed(1);
}
function placePR(){
 const slot=root.querySelector("#prChip"),source=root.querySelector("#prs");
 if(!slot||!source)return;
 const n=parseInt(source.textContent);
 source.hidden=Number.isFinite(n)&&n>0;
 slot.innerHTML=source.hidden?"<article>"+n+"<small>PRs</small></article>":"";
}
function pullReport(r){
 const target=root.querySelector("#prs");
 if(!target||data.private||r.period!==period)return;
 const counts=Object.entries(r.rows||{}).filter(([label])=>included(label));
 target.textContent=r.error?"GitHub unavailable":r.pending?"Reading GitHub…":counts.length?
   counts.reduce((sum,[_,n])=>sum+n,0)+" merged GitHub PRs in linked repositories":"No linked GitHub repositories";placePR();
}
function summary(section) {
  let d = new Date();
  d.setHours(0, 0, 0, 0);
  if (period === "Week") d = shift(d, -((d.getDay() + 6) % 7));
  else d.setDate(1);
  if (period === "Quarter") d.setMonth(Math.floor(d.getMonth() / 3) * 3);
  if (period === "Year") d.setMonth(0);
  const since = period === "All time" ? 0 : +d;
  const done = entries.concat(orgTasks).filter((e) => e.done && e.completed >= since && included(e.ws||e.account));
  section.innerHTML =
    "<nav>" +
    ["Week", "Month", "Quarter", "Year", "All time"]
      .map((x) => btn(x, "period", x, x === period ? "active" : ""))
      .join("") +
    '</nav><nav>'+["All",...list(data.contexts).map(c=>c.name)].map(x=>btn(esc(x),"scope",x,x===scope?"active":"")).join("")+
    btn("Refresh","rescan")+'</nav><h4>Code</h4><div id="code"></div><div id="prs"></div><h4>Agenda</h4><h2>' +
    '<b>'+countLabel(done.length,"task")+'</b> completed · <b>'+meetingHours(since)+' h</b> scheduled</h2><div class="ranks">' +
    done
      .map(
        (e) =>
          "<div>" +
          esc(e.title) +
          "<hr>" +
          key(new Date(e.completed)) +
          "</div>",
      )
      .join("") +
    "</div>";
  if(data.hasPR)send("summary",{period,since:since/1000,pulls:true,force:forceReport});
  send("summary", { period, since: since / 1000,force:forceReport });forceReport=false;
}
function countLabel(n, singular, plural = singular + "s") {
  return n + " " + (n === 1 ? singular : plural);
}
function report(r) {
  if(data.private)return;
  if (data.page !== "done" || period !== r.period) return;
  const items = list(r.rows).filter(x=>included(x.workspace)).sort((a, b) => b.count - a.count);
  const sum = (k) => items.reduce((n, e) => n + (e[k]||0), 0);
  // A host that counts all repositories together says how many there are.
  const projects=r.projects??items.filter(x=>x.count).length;
  document.querySelector("#code").innerHTML = items.length
    ? '<h2><b>'+countLabel(sum("count"),"commit")+'</b> across <b>'+
      countLabel(projects,"repo")+'</b> · <b>'+countLabel(sum("branches"),"branch","branches")+'</b></h2>'+
      '<nav class="metrics">'+Object.entries({Commits:sum("count"),Branches:sum("branches"),Projects:projects,Merges:sum("merges")})
       .filter(([,n])=>n>0).map(([k,n])=>'<article>'+n.toLocaleString()+'<small>'+k+'</small></article>').join("")+'<span id="prChip"></span></nav>'+
      (!(sum("added")+sum("removed"))?"":'<div class="flow"><span>+'+sum("added").toLocaleString()+'</span><i style="--portion:'+100*sum("added")/Math.max(1,sum("added")+sum("removed"))+'%"></i>−'+sum("removed").toLocaleString()+' lines</div>')+
      '<div class="highlights"><div><h4>Largest changes</h4>'+items.flatMap(x=>list(x.largest)).sort((a,b)=>b.lines-a.lines).slice(0,6).map(x=>'<div class="change"><span>'+esc(x.title)+'</span><hr><small>'+esc(x.repo)+(x.lines?' · '+Number(x.lines):'')+'</small></div>').join("")+
      (r.projects!=null?"</div></div>":'</div><div><h4>Projects · '+items.length+' scanned</h4><div class="ranks">' +
      items.filter(x=>x.failed||x.count||x.merges)
        .map(
          (x) =>
            "<div>" +
            esc(x.name) +
            "<hr>" +
            (x.failed ? "Unavailable" : countLabel(x.count, "commit")) +
            "</div>",
        )
        .join("") +
      "</div></div></div>")
    : r.error ? "Git scan failed" : r.pending
      ? "Reading Git history…"
      : r.configured ? "No commits in this period." : words.noRepos;
  placePR();
}
root.onsubmit = (e) => {
  e.preventDefault();
  if(data.page==="finance"&&mode==="Plans")return planAction("planCreate");
  const end=e.target.elements.endTime;
  if(end?.value){
    const start=e.target.elements.time.value;
    if(!start || end.value<=start){
      end.setCustomValidity("Enter a start time and a later end time.");
      end.reportValidity();
      return;
    }
  }
  const item = Object.fromEntries(new FormData(e.target));
  item.date = item.date || selected;
  item.kind = item.currency ? "finance" : item.time ? "meeting" : "task";
  if(data.context)item.account=data.context.account;
  entries.push(item);
  e.target.reset();
  document.activeElement.blur();
  send("save", entries);
};
root.oninput = (e) => {
  if(e.target.type==="range")paintRange(e.target);
  if(e.target.id==="weight")weight=e.target.valueAsNumber;
  if(e.target.id==="offset"){clockOffset=+e.target.value;root.querySelector("#clockRows").innerHTML=clockRows();return}
  if(e.target.type==="time")e.target.form.elements.endTime.setCustomValidity("");
  if(e.target.matches(".scrub input")){
    previewHour=Number(e.target.value);
    paint();drawSky();
    return;
  }
  if(e.target.id==="search"){clipQuery=e.target.value;clipIndex=-1;clipPicked=false;clipDraw()}
};
root.onclick = (e) => {
  if(!e.target.closest(".dateBox"))dateClose();
  const b = e.target.closest("button[data-action]");
  if (!b) return;
  const { action: a, value: v } = b.dataset;
  if(a==="clip")return clipClick(v,b.dataset.id,e);
  if(dockAction(a,v))return;
  // While recording, a click on the resting bar leads to Stop.
  if(a==="open"&&v==="home"&&data.page==="idle"&&recordTime()){pendingTool="Capture";v="tools"}
  if(dateAction(a,v))return;
  if(a.startsWith("plan"))return planAction(a,v);
  if(toolAction(a,v)||suggestAction(a,v))return;
  if(a==="orgAdd"){
    const form=root.querySelector("form"), f=form.elements;
    const title=f.title.value.trim();
    if(!title)return send("org",{action:"add",ws:v});
    if(form.dataset.pending)return;
    form.dataset.pending="yes";
    form.querySelectorAll("input,button").forEach(x=>x.disabled=true);
    return send("org",{action:"capture",ws:v,title,date:f.date?.value||selected,time:f.time.value});
  }
  if(a==="orgToggle"||a==="orgOpen"){
    const t=orgTasks[+v];
    if(t)send("org",{action:a==="orgOpen"?"open":"toggle",ws:t.ws,name:t.title,pos:t.pos,done:t.done});
    return;
  }
  if(a==="inboxScope"){inboxScope=v;render();return}
  if(a==="barFocus"){barFocus=!barFocus;render();return}
  if(a==="focusOpen"){focusOpen=!focusOpen;render();return}
  if(a==="duration"){focusMinutes=+v;render();return}
  if(a==="focusSet"){barFocus=false;focusOpen=false;send("focusMode",{kind:v,minutes:focusMinutes});return}
  if(a==="dismiss"&&v==="0")return send("dismiss",{scope:inboxScope});
  if(a==="unfold"){
    const id=JSON.parse(decodeURIComponent(v));
    if(!unfolded.delete(id))unfolded.add(id);
    render();root.querySelector('[data-action=unfold][data-value="'+CSS.escape(v)+'"]')?.focus({preventScroll:true});return;
  }
  if(["dismiss","saveAlert","forgetAlert","openAlert"].includes(a))return send(a,{ids:JSON.parse(decodeURIComponent(v))});
  if(a==="alertView"){laterView=v==="later";render();return}
  if(a==="routeAlert")return send(a,JSON.parse(decodeURIComponent(v)));
  if(a==="scope"||a==="rescan"){if(a==="scope")scope=v;else forceReport=true;render();return}
  if(a==="tabFocus")return send(a,decodeURIComponent(v));
  if(a==="tabsRefresh")return send(a);
  if(a==="context"){group=1;rowIndex=0;return send(a,Number(v))}
  if(windowAction(a,v))return;
  if(a==="group"){actionTarget=null;group=Number(v);rowIndex=0;render();return}
  if(meetingAction(a,v) || skyAction(a,v))return;
  if(a==="customize"||a==="resetColors"){
    const colors=Array.from(root.querySelectorAll(".customColors input"),el=>el.value);
    if(a==="customize"&&!validPalette(colors)){
      root.querySelector("#contrast").textContent="Use a darker background or lighter accents.";
      return;
    }
    if(a==="customize")journal.colors=colors;else delete journal.colors;
    paint();saveJournal();return;
  }
  if(a==="native")return send(a,v);
  if(a==="look"){
    look=v;theme="own";
    if(journal.colors){delete journal.colors;send("journal",journal)}
    paint();render();Scenes.changed();return send("look",v);
  }
  if(a==="browse"){lookShelf=v;shelfTop=0;render();return}
  if(a==="mixBars"){ // Together again means the open bar follows the one at rest.
    const apart=mixBars||data.openBar!==data.closedBar;
    mixBars=!apart;render();
    return apart&&data.openBar!==data.closedBar&&send("layout",bars[data.closedBar].open||data.closedBar==="original"?data.closedBar:data.openBar);
  }
  if(a==="layout"||a==="closedBar"||a==="openBar")return send(a,v);
  if(a==="show")return Scenes.play();
  if(a==="theme"){
    if(journal.colors){delete journal.colors;send("journal",journal)}
    theme=v;
    paint();
    root.querySelectorAll(".choices button").forEach(x=>x.setAttribute("aria-pressed",x===b));
    return send("theme",v);
  }
  if (a === "today") {
    selected = key(new Date());
    cursor = date(selected);
  } else if (a === "select") {
    selected = v;
    cursor = date(v);
  } else if (a === "swap") {
    jal = !jal;
    cursor = date(selected);
  } else if (a === "month") {
    const first = shift(cursor, 1 - day(cursor, jal));
    cursor = shift(first, +v < 0 ? -1 : 32);
  } else if (a === "privacy") hidden = !hidden;
  else if (a === "category") category = +v;
  else if (a === "period") period = v;
  else if (a === "mode") mode = v;
  else if (a === "tick" || a === "remove") {
    if (a === "tick") {
      entries[v].done = !entries[v].done;
      entries[v].completed = Date.now();
    } else entries.splice(+v, 1);
    return send("save", entries);
  } else return send(a, ["space", "launch", "dismiss"].includes(a) ? +v : v);
  render();
  if(!reduced.matches && a!=="privacy"){
    const dir=a==="month" ? Math.sign(+v) : 1;
    const target=root.querySelector(a==="select"?"aside":"section");
    target?.animate([{opacity:.42,transform:"translateX("+dir*12+"px)"},{opacity:1,transform:"none"}],
      {duration:420,easing:"cubic-bezier(.22,.7,.2,1)"});
  }
};
root.onwheel = (e) => {
  if (e.target.closest('[data-value="sound"]'))
    send("volume", e.deltaY < 0 ? 5 : -5);
};
document.onkeydown = (e) => {
  if(dateKey(e)||playKey(e)||launcherKey(e)||clipKey(e))return;
  if(barFocus&&e.key==="Escape"){barFocus=false;render();return}
  if(data.page==="home"&&!e.metaKey&&!e.altKey&&!e.ctrlKey){
    const target=({w:"windows",l:"launcher",k:"clock",s:"tray",a:"agenda",c:"calendar",f:"finance",d:"done",i:"inbox",t:"menu",p:"appearance",b:"clipboard"})[e.key.toLowerCase()];
    if(target&&shown(target)){e.preventDefault();send("open",target);return}
    if(["ArrowRight","ArrowLeft","Tab"].includes(e.key)){
      const buttons=[...(data.layout==="capsules"?dock:root).querySelectorAll("button:not([disabled])")];
      const dir=e.shiftKey||e.key==="ArrowLeft"?-1:1;
      const idx=buttons.indexOf(document.activeElement);
      buttons[(idx<0?(dir>0?0:buttons.length-1):(idx+dir+buttons.length)%buttons.length)].focus();
      e.preventDefault();return;
    }
  }
  if(data.page==="inbox"&&!data.private&&!e.metaKey&&!e.ctrlKey&&!e.altKey){
    const rows=[...root.querySelectorAll("article .line")];
    const idx=rows.indexOf(document.activeElement?.closest("article .line"));
    if(rows.length&&["ArrowDown","ArrowUp"].includes(e.key)){
      e.preventDefault();
      rows[idx<0?0:(idx+rows.length+(e.key==="ArrowDown"?1:-1))%rows.length].querySelector("button").focus();return;
    }
    if(idx>=0&&e.key==="Delete"){
      e.preventDefault();
      rows[idx].querySelector("[data-action=dismiss],[data-action=forgetAlert]")?.click();return;
    }
  }
  if(windowKey(e))return;
  if(e.key==="Enter" && e.target.id==="town")skyAction("findCity");
  if (e.key === "Escape") send("open", "idle");
};
