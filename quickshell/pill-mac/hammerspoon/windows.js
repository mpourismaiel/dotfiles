let group=1, rowIndex=0;
function groupRows(){return list(data.windows).filter(w=>w.app===group)}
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
function windowPanel(){
 const apps=windowApps(), images=list(data.icons).concat(list(data.extras).map(a=>a.icon));
 group=Math.min(group,apps.length);
 const rows=groupRows(), desks=list(data.desktops);
 rowIndex=Math.max(0,Math.min(rowIndex,rows.length-1));
 const actions=w=>'<div class="winActions">'+btn(w.minimized?"Unminimize":"Minimize","minimize",w.id)+
   btn(w.restore?"Restore size":"Maximize","maximize",w.id)+(data.manualMove?btn('Move in Mission Control ↗','missionControl'):'<small>Move to</small>'+
   desks.map((d,i)=>d.regular&&!list(w.spaces).includes(d.id)?btn(i+1,"moveWindow",d.id,"","Move to desktop "+(i+1)):"").join(""))+'</div>';
 return contextButtons()+'<div class="desktopList">'+desks.map((d,i)=>btn((d.regular?"Desktop ":"Full screen ")+(i+1)+(d.account?" · "+esc(d.account):""),"space",d.id,d.id===data.focused?"picked":"")).join("")+'</div>'+
 '<div class="windowApps">'+apps.map((a,i)=>{
   const count=list(data.windows).filter(w=>w.app===i+1).length;
   return btn((images[i]?'<img src="'+images[i]+'" alt="">':esc(a[0]))+(count>1?'<sup>'+count+'</sup>':""),"group",i+1,group===i+1?"picked":"",esc(a).replaceAll('"',"&quot;"));
 }).join("")+'</div>'+(apps[group-1]==="Firefox"&&list(data.contexts).length?tabPanel():"")+'<h4>'+esc(apps[group-1])+'</h4>'+
 (rows.length?rows.map((w,i)=>'<div class="windowLine">'+btn('<small>'+(i+1)+'</small><span>'+esc(w.title||"Untitled")+'</span><small>'+(w.minimized?"Minimized · ":"")+esc(w.desktop)+'</small>',"window",w.id,"windowRow"+(i===rowIndex?" picked":""))+
 btn("•••","windowMenu",w.id,"","Window actions")+'</div>'+(w.id===actionTarget?actions(w):"")).join(""):
 (apps[group-1]==="Firefox"&&list(data.tabs).length?"":btn("Launch "+esc(apps[group-1]),"launch",group)));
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
 root.querySelector(".windowRow.picked")?.scrollIntoView({block:"nearest"});
 return true;
}

// Previews a group after 185 ms without activating the app.
let previewTimer;
document.addEventListener("pointerover",event=>{
 const button=event.target.closest('[data-action="group"]');
 if(!button||button.contains(event.relatedTarget))return;
 clearTimeout(previewTimer);
 previewTimer=setTimeout(()=>{
   if(!button.isConnected||!button.matches(":hover")||actionTarget||group===+button.dataset.value)return;
   const scroll=button.parentElement.scrollLeft;
   button.click();
   const strip=root.querySelector(".windowApps");
   if(strip)strip.scrollLeft=scroll;
 },185);
});
