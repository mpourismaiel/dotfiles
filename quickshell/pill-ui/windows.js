let group=1, rowIndex=0;
function groupRows(){return list(data.windows).filter(w=>w.app===group)}
// Who each app is, in the order of the page, so the page stays on one when others come and go.
// A name is not enough: two apps can share it. Those without a key of the host are told apart by their order.
function appKeys(d){
 const seen=new Map(), keys=list(d.appKeys);
 return list(d.apps).map((name,i)=>"pin "+(keys[i]||"named "+name)).concat(list(d.extras).map(a=>"app "+(a.key||a.bundle||"named "+a.name)))
   .map(key=>{const n=(seen.get(key)||0)+1;seen.set(key,n);return key+" "+n});
}
function keepGroup(prev){
 const was=appKeys(prev)[group-1], n=was?appKeys(data).indexOf(was):-1;
 if(n>=0)group=n+1;
}
function contextButtons(){
 const contexts=list(data.contexts);
 if(!contexts.length)return "";
 return '<div class="contexts">'+btn("All mail","context",0,data.context?"":"picked","Show all tabs and mail on this desktop")+
 contexts.map((c,i)=>btn(esc(c.name),"context",i+1,data.context?.name===c.name?"picked":"","Assign Firefox tabs and inbox to this desktop")).join("")+'</div>';
}
let actionTarget=null;
const windowApps=()=>data.apps.concat(list(data.extras).map(a=>a.name));
function tabPanel(){
 const tabs=list(data.tabs).filter(t=>!data.context||t.account===data.context.account);
 const title=data.context?.name||"All accounts";
 return '<div class="workspaceViews"><div><div class="row"><h4>'+esc(title)+' · '+tabs.length+' tabs</h4>'+
   btn("Refresh","tabsRefresh")+'</div><div class="tabList">'+
   (tabs.map(t=>btn('<span>'+esc(t.title)+'</span><small>'+esc(t.account)+'</small>',"tabFocus",encodeURIComponent(t.id),"tabLink"+(t.selected?" picked":""))).join("")||
   '<p>'+(data.tabStatus==="loading"?"Reading Firefox…":data.tabStatus==="offline"?"Open Firefox Workspaces, then refresh.":"No tabs in this workspace.")+'</p>')+
   '</div></div><div class="deskMail">'+accountsPanel("mail")+'</div></div>';
}
// One app: a dot when it has a window, a line when that window is in use, and a count from two.
function appButton(name,image,n){
 const wins=list(data.windows).filter(w=>w.app===n), used=wins.some(w=>w.active);
 const says=name+" · "+(wins.length?countLabel(wins.length,"window")+(wins.every(w=>w.minimized)?", minimized":"")+(used?", in use":""):"no open window");
 return '<button class="'+(group===n?"picked":"")+'" data-action="group" data-value="'+n+'" title="'+esc(says)+'" aria-label="'+esc(says)+'" aria-pressed="'+(group===n)+'">'+
   (pic(image)?'<img src="'+pic(image)+'" alt="">':esc(name[0]))+(wins.length>1?'<sup>'+wins.length+'</sup>':"")+(wins.length?'<i class="mark'+(used?" active":"")+'"></i>':"")+'</button>';
}
// The page is as large as what is on it, up to the room the host gives. Its width counts the
// windows of every app, so it stays the same from app to app and only the height follows.
let fitMark="";
function fitWindows(){
 if(data.page!=="windows"||!root.querySelector("section"))return;
 const section=root.querySelector("section"), bare=data.panel?0:68, before=[root.offsetWidth,root.offsetHeight];
 const room=data.room??={w:data.panel?.w??data.width-bare,h:data.panel?.h??data.height};
 root.style.width=room.w+"px";root.style.height=room.h+"px";
 const around=room.h-section.offsetHeight, top=section.scrollTop;
 root.classList.add("measuring");
 const w=Math.min(room.w,Math.max(500,root.offsetWidth+1));
 root.classList.remove("measuring");root.style.width=w+"px";section.style.height="auto";
 const h=Math.min(room.h,section.offsetHeight+around+1);
 section.style.height="";root.style.height=h+"px";section.scrollTo({top,behavior:"instant"});
 if(data.panel)data.panel={w,h};else{data.width=w+bare;data.height=h}
 // This bar is as wide as the page below it.
 if(data.dock&&bars[data.bar]?.page?.[0]==="panel")data.dock.w=w;
 const mark=w+" "+h;
 if(mark!==fitMark){fitMark=mark;send("fit",{w,h})}
 return before;
}
// The same for a page that is already open. It grows into its new size.
function refitWindows(){
 const before=fitWindows();
 if(!before||before[0]===root.offsetWidth&&before[1]===root.offsetHeight)return;
 if(data.layout==="capsules"){
   barShape=dockShape();drawDock(); // wider or narrower, but not a new bar that comes in
   const dx=Math.max(0,(root.offsetWidth-before[0])/2), dy=Math.max(0,root.offsetHeight-before[1]);
   root.getAnimations().filter(a=>a.id==="resize").forEach(a=>a.cancel());
   if((dx||dy)&&!reduced.matches)growPage(dx,dy,160);
 }
 Scenes.changed();
}
document.fonts.addEventListener?.("loadingdone",refitWindows);
function windowPanel(){
 const apps=windowApps(), images=list(data.icons).concat(list(data.extras).map(a=>a.icon));
 group=Math.max(1,Math.min(group,apps.length));
 const rows=groupRows(), desks=list(data.desktops);
 rowIndex=Math.max(0,Math.min(rowIndex,rows.length-1));
 const place=w=>(w.minimized?"Minimized · ":"")+esc(w.desktop);
 const actions=w=>'<div class="winActions">'+btn(w.minimized?"Unminimize":"Minimize","minimize",w.id)+
   btn(w.restore?"Restore size":"Maximize","maximize",w.id)+(data.manualMove?btn('Move in Mission Control ↗','missionControl'):'<small>Move to</small>'+
   desks.map((d,i)=>d.regular&&!list(w.spaces).includes(d.id)?btn(i+1,"moveWindow",d.id,"","Move to desktop "+(i+1)):"").join(""))+'</div>';
 return contextButtons()+'<div class="desktopList">'+desks.map((d,i)=>btn((d.regular?"Desktop ":"Full screen ")+(i+1)+(d.account?" · "+esc(d.account):""),"space",d.id,d.id===data.focused?"picked":"")).join("")+'</div>'+
 '<div class="windowApps">'+apps.map((a,i)=>appButton(a,images[i],i+1)).join("")+'</div>'+
 '<div class="widest">'+list(data.windows).map(w=>'<div><small>1</small><span>'+esc(w.title||"Untitled")+'</span><small>'+place(w)+'</small></div>').join("")+'</div>'+
 (!apps.length?"<p>No open windows and no pinned apps.</p>":(apps[group-1]==="Firefox"&&list(data.contexts).length?tabPanel():"")+'<h4>'+esc(apps[group-1])+'</h4>'+
 (rows.length?rows.map((w,i)=>'<div class="windowLine">'+btn('<small>'+(i+1)+'</small><span>'+esc(w.title||"Untitled")+'</span><small>'+place(w)+'</small>',"window",w.id,"windowRow"+(i===rowIndex?" picked":""))+
 btn("•••","windowMenu",w.id,"","Window actions")+'</div>'+(w.id===actionTarget?actions(w):"")).join(""):
 (apps[group-1]==="Firefox"&&list(data.tabs).length?"":btn("Launch "+esc(apps[group-1]),"launch",group))));
}
function windowAction(a,v){
 if(data.page!=="windows"||data.private)return false;
 if(a==="windowMenu"){
   actionTarget=actionTarget===+v?null:+v;render();
   root.querySelector(".winActions")?.scrollIntoView({block:"nearest"});return true;
 }
 if(["minimize","maximize","moveWindow"].includes(a)){
   send("windowAction",{id:actionTarget,verb:a==="moveWindow"?"move":a,destination:+v});
   actionTarget=null;render();return true;
 }
 return false;
}
document.addEventListener("contextmenu",e=>{
 const b=e.target.closest(".windowRow");
 if(!b)return;
 e.preventDefault();windowAction("windowMenu",b.dataset.value);
});
function windowKey(e){
 if(data.page!=="windows"||data.private)return false;
 if(e.key==="Escape" && actionTarget){actionTarget=null;render();return true}
 if(e.key==="Enter" && e.target.closest("button"))return false;
 const rows=groupRows();
 if(e.key==="ArrowRight"||e.key==="ArrowLeft"){
   group=Math.min(windowApps().length,Math.max(1,group+(e.key==="ArrowLeft"?-1:1)));rowIndex=0;
 }else if(e.key==="ArrowDown"||e.key==="ArrowUp")rowIndex+=e.key==="ArrowDown"?1:-1;
 else if(/^[1-9]$/.test(e.key)||e.key==="Enter"){
   e.preventDefault();
   const target=rows[e.key==="Enter"?rowIndex:Number(e.key)-1];
   if(target)send("window",target.id);
   else if(!rows.length&&e.key==="Enter")send("launch",group);
   return true;
 }else return false;
 e.preventDefault();actionTarget=null;render();
 root.querySelector(e.key==="ArrowUp"||e.key==="ArrowDown"?".windowRow.picked":".windowApps .picked")?.scrollIntoView({block:"nearest",behavior:"instant"});
 return true;
}

// Previews a group after 185 ms without activating the app.
// A page drawn again under a pointer that lies still is not pointing.
let previewTimer, previewAt="";
document.addEventListener("pointerover",event=>{
 const button=event.target.closest('[data-action="group"]'), at=event.clientX+" "+event.clientY, still=at===previewAt;
 previewAt=at;
 if(still||!button||button.contains(event.relatedTarget))return;
 clearTimeout(previewTimer);
 previewTimer=setTimeout(()=>{
   if(!button.isConnected||!button.matches(":hover")||actionTarget||group===+button.dataset.value)return;
   button.click();
 },185);
});
