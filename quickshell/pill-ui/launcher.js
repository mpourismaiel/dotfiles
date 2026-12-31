// Launcher: apps, Pill pages and sums in one field.
let launchApps=[],launchIcons=Object.create(null),launchQuery="",launchIndex=0;
// Favorites and pins as the host keeps them. null: it keeps none, so there are no tabs
// and there is no menu (a Mac). The field always has the keyboard, also under a menu.
let launchSaved=null,launchTab="all",launchShown=[],launchAsking=false,launchMenu=null,launchDrag=null,launchSkip=false,launchMoved=false;
// A small arithmetic reader. Text never reaches eval.
function calculate(text){
  const src=text.toLowerCase().replace(/[×x]/g,"*").replace(/÷/g,"/").replace(/−/g,"-").replace(/,/g,"").replace(/\s+of\s+/g,"*").replace(/\s+/g,"");
  if(!/\d/.test(src)||!/[-+*/^%(]|sqrt/.test(src.slice(1))&&!src.startsWith("sqrt"))return null;
  const tokens=src.match(/\d*\.\d+|\d+\.?|sqrt|pi|[-+*/^%()]/g);
  if(!tokens||tokens.join("")!==src)return null;
  let i=0;
  const eat=t=>tokens[i]===t&&(i++,true);
  function atom(){
    if(eat("(")){const v=sum();if(!eat(")"))throw 0;return v}
    if(eat("sqrt"))return Math.sqrt(atom());
    if(eat("pi"))return Math.PI;
    const n=Number(tokens[i++]);
    if(!Number.isFinite(n))throw 0;
    return n;
  }
  function percent(){let v=atom();while(eat("%"))v/=100;return v}
  function power(){const v=percent();return eat("^")?v**unary():v}
  function unary(){return eat("-")?-unary():eat("+")?unary():power()}
  function product(){let v=unary();for(;;){if(eat("*"))v*=unary();else if(eat("/"))v/=unary();else return v}}
  function sum(){
    let v=product();
    for(;;){
      const sign=eat("+")?1:eat("-")?-1:0;
      if(!sign)return v;
      const from=i, right=product();
      // 200 + 10% adds ten percent of 200, as on a pocket calculator.
      v+=sign*(i-from===2&&tokens[i-1]==="%"?v*right:right);
    }
  }
  try{const v=sum();return i===tokens.length&&Number.isFinite(v)?+v.toPrecision(12):null}catch{return null}
}
function launcherMatches(){
  const q=launchQuery.trim().toLowerCase(), uses=journal.launches||{}, sum=calculate(launchQuery);
  const row=(a,score)=>({kind:"app",name:a.name,path:a.path,score}), used=a=>Object.hasOwn(uses,a.path)&&uses[a.path]||0;
  if(!q&&launchSaved)return (launchTab==="favorites"?favoriteApps():launchApps).map(a=>row(a,1));
  const score=name=>{
    const n=name.toLowerCase();
    if(!q)return 1;
    return n===q?5:n.startsWith(q)?4:n.split(/[\s-]+/).some(w=>w.startsWith(q))?3:n.includes(q)?2:fuzzy(name,q)?1:0;
  };
  const apps=launchApps.map(a=>row(a,score(a.name)))
    .filter(a=>a.score).sort((a,b)=>b.score-a.score||used(b)-used(a)||a.name.localeCompare(b.name));
  const pages=q?Object.entries(names).filter(([id])=>!["meeting","launcher","home"].includes(id)&&shown(id))
    .map(([id,name])=>({kind:"page",id,name,score:score(name)})).concat(toolTiles.filter(([name,a])=>a==="toolOpen"&&shown(name)).map(([name,,tool])=>({kind:"page",id:"tools",tool,name,score:score(name)})))
    .filter(p=>p.score>1).sort((a,b)=>b.score-a.score):[];
  const secret=q&&Scenes.all[look]?.egg?.word===q?[{kind:"egg",name:"You found it. Press Return"}]:[];
  return [...secret,...(sum!==null?[{kind:"sum",name:sum.toLocaleString("en-US",{maximumFractionDigits:10}),value:String(sum)}]:[]),
    ...apps.slice(0,q?6:12),...pages.slice(0,3),...(q?[{kind:"spotlight",name:words.search}]:[])];
}
const launchHas=(what,path)=>list(launchSaved?.[what]).includes(path);
// In the saved order. An app that is not installed now stays saved, but has no tile.
function favoriteApps(){
  const apps=new Map(launchApps.map(a=>[a.path,a]));
  return [...new Set(list(launchSaved?.favorites))].map(id=>apps.get(id)).filter(Boolean);
}
const launchField=()=>root.querySelector("#launchQuery");
const launchSorts=()=>!!launchSaved&&launchTab==="favorites"&&!launchQuery.trim();
function launcherPage(){
  const tab=(name,label)=>'<button role="tab" data-action="launchTab" data-value="'+name+'">'+label+'</button>';
  return '<div class="launchField">'+icon("Search")+'<input id="launchQuery" autocomplete="off" spellcheck="false" placeholder="Search apps or type a sum" aria-label="Search apps or type a sum" role="combobox" aria-expanded="true" aria-controls="launchRows" value="'+esc(launchQuery)+'"></div>'+
    (launchSaved?'<div class="launchTabs"><div role="tablist" aria-label="Apps">'+tab("favorites","Favorites")+tab("all","All apps")+'</div><small id="launchHint"></small></div>':"")+
    '<div id="launchRows" role="listbox" aria-label="Apps and results"></div>';
}
function launcherEmpty(){
  if(!launchApps.length)return "<p>Reading apps…</p>";
  if(!launchSorts())return "<p>No matches.</p>";
  return '<div class="launchNone"><p>'+(list(launchSaved.favorites).length?"Your favorites are not installed now. They come back with the apps.":"No favorites yet. Right-click an app to add it here.")+'</p>'+btn("Show all apps","launchTab","all")+'</div>';
}
function launcherRows(){
  const box=root.querySelector("#launchRows");
  if(!box||launchDrag?.moved)return; // The end of a drag draws them.
  const rows=launchShown=launcherMatches(), grid=!launchQuery.trim(), marked=!launchSorts();
  launchIndex=Math.max(0,Math.min(launchIndex,rows.length-1));
  box.className=!rows.length?"":grid?"launchGrid":"launchList";
  box.innerHTML=rows.map((r,i)=>'<button role="option" id="launch'+i+'" tabindex="-1" data-action="launchRow" data-value="'+i+'">'+
    (r.kind==="app"?launcherPicture(r)+(marked&&launchHas("favorites",r.path)?'<i class="launchStar" title="Favorite">'+icon("Star")+'</i>':""):
      icon(r.kind==="egg"?"Appearance":r.kind==="sum"?"Finance":r.kind==="spotlight"?"Search":"Launcher"))+
    '<span>'+esc(r.name)+'</span>'+(grid?"":'<small>'+({app:"App",page:"Pill",sum:"Copy result",egg:looks[look][0],spotlight:""})[r.kind]+'</small>')+'</button>').join("")||launcherEmpty();
  root.querySelectorAll(".launchTabs [role=tab]").forEach(b=>{
    const on=grid&&b.dataset.value===launchTab;
    b.classList.toggle("active",on);b.setAttribute("aria-selected",on);
  });
  const hint=root.querySelector("#launchHint");
  if(hint)hint.textContent=launchSorts()&&rows.length>1?"Drag to reorder · Right-click for more":rows.some(r=>r.kind==="app")?"Right-click an app for more":"";
  launcherPick(launchIndex);
  launcherAsk();
}
function launcherPicture(r){
  const art=pic(launchIcons[r.path]);
  return art?'<img alt="" draggable="false" src="'+art+'">':'<span class="noIcon">'+esc(r.name[0])+'</span>';
}
// The row that Return takes. seen: scroll to it.
function launcherPick(i,seen){
  launchIndex=i;
  root.querySelectorAll("#launchRows [role=option]").forEach((b,n)=>{b.classList.toggle("picked",n===i);b.setAttribute("aria-selected",n===i)});
  const b=root.querySelector("#launch"+i);
  if(!launcherMenuOpen())launchField()?.setAttribute("aria-activedescendant",b?b.id:"");
  if(seen)b?.scrollIntoView({block:"nearest",behavior:"instant"});
}
// Icons come in small groups, because a host reads them while it draws.
function launcherAsk(){
  if(launchAsking||data.page!=="launcher")return;
  const missing=launchShown.filter(r=>r.kind==="app"&&launchIcons[r.path]===undefined).slice(0,24).map(r=>r.path);
  if(missing.length){launchAsking=true;missing.forEach(p=>launchIcons[p]="");send("launcherIcons",missing)}
}
function launcherOpen(){
  launchIndex=0;launchMenu=launchDrag=null;launchAsking=launchMoved=false;
  for(const p in launchIcons)if(!launchIcons[p])delete launchIcons[p]; // An answer that never came.
  launchTab=favoriteApps().length?"favorites":"all";
  launcherRows();
  const field=launchField();
  field.focus();field.select();
}
function launcherShow(tab){
  launchTab=tab;launchQuery="";launchIndex=0;
  const field=launchField();
  field.value="";field.focus();
  launcherRows();
  root.querySelector("section").scrollTo({top:0,behavior:"instant"});
}
function launcherApps(value){launchApps=list(value);if(data.page==="launcher")launcherRows()}
function launcherArt(value){
  Object.assign(launchIcons,value);launchAsking=false;
  if(data.page!=="launcher")return;
  // In place, so a click that is under way still lands.
  root.querySelectorAll("#launchRows .noIcon").forEach(e=>{const r=launchShown[e.parentElement.dataset.value];if(r&&pic(launchIcons[r.path]))e.outerHTML=launcherPicture(r)});
  launcherAsk();
}
function launcherSaved(value){
  const first=!launchSaved, picked=launchShown[launchIndex]?.path;
  const next={favorites:list(value?.favorites),pinned:list(value?.pinned)}, same=JSON.stringify(next)===JSON.stringify(launchSaved);
  launchSaved=next;
  if(data.page!=="launcher"||same&&!launchMoved)return; // Tiles that are the same stay, so a click lands.
  launchMoved=false;
  if(first)return render();
  const i=launchSorts()?favoriteApps().findIndex(a=>a.path===picked):-1;
  if(i>=0)launchIndex=i; // The same app stays picked when it moves.
  launcherRows();
  if(i>=0)launcherPick(i,true);
}
function launchRow(i){
  const row=launchShown[i];
  if(!row)return;
  if(row.kind==="egg"){Scenes.play();return}
  if(row.kind==="sum"){send("textCopy",row.value);launchQuery=row.value;launchField().value=launchQuery;launcherRows();return}
  launchQuery="";
  if(row.kind==="page"){if(row.tool)pendingTool=row.tool;return send("open",row.id)}
  if(row.kind==="spotlight")return send("spotlight");
  journal.launches={...(Array.isArray(journal.launches)?{}:journal.launches),[row.path]:((journal.launches||{})[row.path]||0)+1};
  if(!data.private)send("journal",journal);
  send("launchPath",row.path);
}
// ---- the menu of one app ----
const launcherMenuOpen=()=>!!launchMenu?.box.isConnected;
function launcherMenu(i,x,y,keys){
  const row=launchShown[i], app=row?.kind==="app"&&launchApps.find(a=>a.path===row.path);
  if(!launchSaved||!app)return;
  launcherMenuClose();
  launcherPick(i);
  const id=app.path, liked=launchHas("favorites",id), pinned=launchHas("pinned",id), own=list(app.actions);
  const rows=[...own.map(a=>["Start",a.name,"appAction",{id,action:a.id}]),
    ["Star",liked?"Remove from Favorites":"Add to Favorites","favorite",{id,on:!liked},liked],
    ["Pin",pinned?"Unpin from taskbar":"Pin to taskbar","pinApp",{id,on:!pinned},pinned]];
  const box=document.createElement("div");
  box.id="launchMenu";box.setAttribute("role","menu");box.setAttribute("aria-label",app.name);
  box.innerHTML='<small>'+esc(app.name)+'</small>'+rows.map(([glyph,label,,,on],n)=>(n&&n===own.length?"<hr>":"")+
    '<button role="menuitem" id="launchMenu'+n+'" tabindex="-1" class="'+(on?"on":"")+'" data-action="launchMenuRow" data-value="'+n+'">'+icon(glyph)+'<span>'+esc(label)+'</span></button>').join("");
  root.append(box);
  // Beside the pointer and always whole inside the page: nothing is drawn or clicked outside it.
  const page=root.getBoundingClientRect(), fit=(at,size,room)=>Math.max(8,Math.min(at,room-size-8));
  box.style.left=fit(x-page.left,box.offsetWidth,root.clientWidth)+"px";
  box.style.top=fit(y-page.top,box.offsetHeight,root.clientHeight)+"px";
  launchMenu={box,rows,at:-1};launchDrag=null;
  launchField().focus({preventScroll:true});
  launcherMenuPick(keys?0:-1);
}
function launcherMenuPick(n){
  launchMenu.at=n;
  launchMenu.box.querySelectorAll("button").forEach((b,i)=>{b.classList.toggle("picked",i===n);if(i===n)b.scrollIntoView({block:"nearest",behavior:"instant"})});
  launchField()?.setAttribute("aria-activedescendant","launchMenu"+(n<0?"":n));
}
function launcherMenuClose(){
  if(!launcherMenuOpen())return false;
  launchMenu.box.remove();launchMenu=null;
  launcherPick(launchIndex);
  return true;
}
function launcherMenuRun(n){
  const row=launchMenu?.rows[n];
  launcherMenuClose();
  if(row)send(row[2],row[3]);
}
// True when the menu took the key. Any other key closes it and goes on to the field.
function launcherMenuKey(e){
  const n=launchMenu.rows.length, at=launchMenu.at, step={ArrowDown:(at+1)%n,ArrowUp:(at<=0?n:at)-1,Home:0,End:n-1}[e.key];
  if(["Shift","Control","Alt","Meta"].includes(e.key))return false;
  if(step!==undefined)launcherMenuPick(step);
  else if(e.key==="Enter"||e.key===" "&&at>=0)launcherMenuRun(at);
  else{launcherMenuClose();if(!["Escape","Tab","ContextMenu","F10","ArrowLeft","ArrowRight"].includes(e.key))return false}
  e.preventDefault();return true;
}
function launcherKey(e){
  if(data.page!=="launcher")return false;
  if(launchDrag?.moved){if(e.key==="Escape")launcherDrop(false);e.preventDefault();return true}
  if(launcherMenuOpen()&&launcherMenuKey(e))return true;
  const field=launchField(), typed=launchQuery.trim(), inField=document.activeElement===field;
  if(launchSaved&&(e.key==="ContextMenu"||e.key==="F10"&&e.shiftKey)){
    const b=root.querySelector("#launch"+launchIndex);
    b?.scrollIntoView({block:"nearest",behavior:"instant"});
    if(b){const r=b.getBoundingClientRect();launcherMenu(launchIndex,r.left+(typed?60:r.width/2),r.top+r.height/2,true)}
    e.preventDefault();return true;
  }
  if(e.metaKey||e.ctrlKey)return false;
  const step={ArrowDown:typed?1:4,ArrowUp:typed?-1:-4,...(typed?{}:{ArrowRight:1,ArrowLeft:-1})}[e.key];
  if(e.altKey){
    if(!step||!launchSorts()||!launchShown.length)return false;
    send("favoriteMove",{id:launchShown[launchIndex].path,by:step});
    e.preventDefault();return true;
  }
  if(!inField&&e.target.closest?.("button")&&(e.key==="Enter"||e.key===" "))return false; // That button's own key.
  if(!inField&&(step||e.key.length===1&&e.key!==" "))field.focus(); // What is typed always lands in the field.
  if(step){
    const n=launchShown.length;
    if(n)launcherPick(Math.max(0,Math.min(n-1,launchIndex+step)),true);
  }else if(e.key==="Enter")launchRow(launchIndex);
  else if(e.key==="Tab"&&launchSaved&&inField&&!e.shiftKey)launcherShow(launchTab==="favorites"?"all":"favorites");
  else if(e.key==="Escape"&&launchQuery){launchQuery="";field.value="";launcherRows()}
  else return false;
  e.preventDefault();return true;
}
root.addEventListener("input",e=>{
  if(e.target.id==="launchQuery"){launcherMenuClose();launchQuery=e.target.value;launchIndex=0;launcherRows()}
});
// ---- the pointer: the menu, and favorites that are dragged to another place ----
document.addEventListener("contextmenu",e=>{
  if(data.page!=="launcher"||!launchSaved)return;
  e.preventDefault();
  const b=e.target.closest("#launchRows [role=option]");
  if(b&&!launchDrag?.moved)launcherMenu(+b.dataset.value,e.clientX,e.clientY);
});
// A press on a tile must not take the keyboard from the field.
document.addEventListener("mousedown",e=>{if(data.page==="launcher"&&root.contains(e.target)&&!e.target.closest("input"))e.preventDefault()});
document.addEventListener("pointerdown",e=>{
  launchSkip=false;
  if(data.page!=="launcher")return;
  if(launchDrag){launcherDrop(false);return} // Another button ends a drag.
  if(launcherMenuOpen()&&!e.target.closest("#launchMenu")){launcherMenuClose();launchSkip=e.button===0;return}
  const tile=e.button===0&&launchSorts()&&e.target.closest("#launchRows [role=option]");
  if(tile){const r=tile.getBoundingClientRect();launchDrag={tile,id:e.pointerId,x:e.clientX,y:e.clientY,left:e.clientX-r.left,top:e.clientY-r.top,moved:false}}
},true);
// A menu that opens under a still pointer gets pointer events too. Only a real move picks a row.
let launchPointer="";
document.addEventListener("pointermove",e=>{
  const now=e.screenX+","+e.screenY, moved=now!==launchPointer, b=moved&&launcherMenuOpen()&&e.target.closest("#launchMenu button");
  launchPointer=now;
  if(b&&launchMenu.at!==+b.dataset.value)launcherMenuPick(+b.dataset.value);
},true);
document.addEventListener("pointermove",e=>{
  const d=launchDrag;
  if(!d||e.pointerId!==d.id)return;
  if(!d.tile.isConnected){launchDrag=null;return}
  if(!d.moved){
    if(Math.hypot(e.clientX-d.x,e.clientY-d.y)<7)return;
    d.moved=true;d.tile.setPointerCapture(d.id);d.tile.classList.add("dragged");
  }
  const tiles=[...d.tile.parentElement.children], page=root.querySelector("section"), view=page.getBoundingClientRect();
  const under=tiles.find(t=>{const r=t.getBoundingClientRect();return t!==d.tile&&e.clientX>=r.left&&e.clientX<r.right&&e.clientY>=r.top&&e.clientY<r.bottom});
  if(under)tiles.indexOf(under)>tiles.indexOf(d.tile)?under.after(d.tile):under.before(d.tile);
  if(e.clientY<view.top+90)page.scrollBy({top:-14,behavior:"instant"});else if(e.clientY>view.bottom-34)page.scrollBy({top:14,behavior:"instant"});
  d.tile.style.transform="none";
  const r=d.tile.getBoundingClientRect();
  const left=Math.max(view.left+2,Math.min(e.clientX-d.left,view.left+page.clientWidth-r.width-2)); // Not past the sides.
  d.tile.style.transform="translate("+(left-r.left)+"px,"+(e.clientY-d.top-r.top)+"px)";
});
function launcherDrop(keep){
  const d=launchDrag;
  launchDrag=null;
  if(!d?.moved)return;
  launchSkip=true; // The click that ends a drag starts nothing.
  const from=+d.tile.dataset.value, by=[...d.tile.parentElement.children].indexOf(d.tile)-from;
  d.tile.classList.remove("dragged");d.tile.style.transform="";
  if(keep&&by){launchIndex=from;launchMoved=true;send("favoriteMove",{id:launchShown[from].path,by})} // The answer draws them again.
  else launcherRows();
}
document.addEventListener("pointerup",e=>{if(e.pointerId===launchDrag?.id)launcherDrop(true)});
document.addEventListener("pointercancel",e=>{if(e.pointerId===launchDrag?.id)launcherDrop(false)});
document.addEventListener("wheel",e=>{if(!e.target.closest?.("#launchMenu"))launcherMenuClose()},{passive:true});
document.addEventListener("click",e=>{
  if(launchSkip&&e.detail){e.preventDefault();e.stopImmediatePropagation()}
  launchSkip=false;
},true);
