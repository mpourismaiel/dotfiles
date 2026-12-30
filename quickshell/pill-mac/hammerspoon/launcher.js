// Launcher: apps, Pill pages and sums in one field.
let launchApps=[],launchIcons={},launchQuery="",launchIndex=0;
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
  const score=name=>{
    const n=name.toLowerCase();
    if(!q)return 1;
    return n===q?5:n.startsWith(q)?4:n.split(/[\s-]+/).some(w=>w.startsWith(q))?3:n.includes(q)?2:fuzzy(name,q)?1:0;
  };
  const apps=launchApps.map((a,i)=>({kind:"app",name:a.name,index:i,path:a.path,score:score(a.name)}))
    .filter(a=>a.score).sort((a,b)=>b.score-a.score||(uses[b.path]||0)-(uses[a.path]||0)||a.name.localeCompare(b.name));
  const pages=q?Object.entries(names).filter(([id])=>!["meeting","launcher","menu","home"].includes(id))
    .map(([id,name])=>({kind:"page",id,name,score:score(name)})).filter(p=>p.score>1):[];
  const secret=q&&Scenes.all[look]?.egg?.word===q?[{kind:"egg",name:"You found it. Press Return"}]:[];
  return [...secret,...(sum!==null?[{kind:"sum",name:sum.toLocaleString("en-US",{maximumFractionDigits:10}),value:String(sum)}]:[]),
    ...apps.slice(0,q?6:12),...pages.slice(0,3),...(q?[{kind:"spotlight",name:"Search the Mac with Spotlight"}]:[])];
}
function launcherPage(){
  return '<div class="launchField">'+icon("Search")+'<input id="launchQuery" autocomplete="off" spellcheck="false" placeholder="Search apps or type a sum" aria-label="Search apps or type a sum" value="'+esc(launchQuery).replaceAll('"',"&quot;")+'"></div><div id="launchRows"></div>';
}
function launcherRows(){
  const box=root.querySelector("#launchRows");
  if(!box)return;
  const rows=launcherMatches(), grid=!launchQuery.trim();
  launchIndex=Math.max(0,Math.min(launchIndex,rows.length-1));
  box.className=grid?"launchGrid":"launchList";
  box.innerHTML=rows.map((r,i)=>'<button data-action="launchRow" data-value="'+i+'" class="'+(i===launchIndex?"picked":"")+'">'+
    (r.kind==="app"?(launchIcons[r.path]?'<img alt="" src="'+launchIcons[r.path]+'">':'<span class="noIcon">'+esc(r.name[0])+'</span>'):
      icon(r.kind==="egg"?"Appearance":r.kind==="sum"?"Finance":r.kind==="spotlight"?"Search":"Launcher"))+
    '<span>'+esc(r.name)+'</span>'+(grid?"":'<small>'+({app:"App",page:"Pill",sum:"Copy result",egg:looks[look][0],spotlight:""})[r.kind]+'</small>')+'</button>').join("")||
    "<p>"+(launchApps.length?"No matches.":"Reading apps…")+"</p>";
  const missing=rows.filter(r=>r.kind==="app"&&launchIcons[r.path]===undefined).map(r=>r.path);
  if(missing.length){missing.forEach(p=>launchIcons[p]="");send("launcherIcons",missing)}
}
function launcherOpen(){
  launchIndex=0;launcherRows();
  const field=root.querySelector("#launchQuery");
  field.focus();field.select();
}
function launcherApps(value){launchApps=list(value);if(data.page==="launcher")launcherRows()}
function launcherArt(value){Object.assign(launchIcons,value);if(data.page==="launcher")launcherRows()}
function launchRow(i){
  const row=launcherMatches()[i];
  if(!row)return;
  if(row.kind==="egg"){Scenes.play();return}
  if(row.kind==="sum"){send("textCopy",row.value);launchQuery=row.value;const f=root.querySelector("#launchQuery");f.value=launchQuery;launcherRows();return}
  launchQuery="";
  if(row.kind==="page")return send("open",row.id);
  if(row.kind==="spotlight")return send("spotlight");
  journal.launches={...(Array.isArray(journal.launches)?{}:journal.launches),[row.path]:((journal.launches||{})[row.path]||0)+1};
  if(!data.private)send("journal",journal);
  send("launchPath",row.path);
}
function launcherKey(e){
  if(data.page!=="launcher"||e.metaKey||e.ctrlKey||e.altKey)return false;
  const step={ArrowDown:launchQuery.trim()?1:4,ArrowUp:launchQuery.trim()?-1:-4,...(launchQuery.trim()?{}:{ArrowRight:1,ArrowLeft:-1})}[e.key];
  if(step){
    const n=launcherMatches().length;
    if(n)launchIndex=Math.max(0,Math.min(n-1,launchIndex+step));
    launcherRows();
  }else if(e.key==="Enter")launchRow(launchIndex);
  else if(e.key==="Escape"&&launchQuery){launchQuery="";root.querySelector("#launchQuery").value="";launcherRows()}
  else return false;
  e.preventDefault();return true;
}
root.addEventListener("input",e=>{
  if(e.target.id==="launchQuery"){launchQuery=e.target.value;launchIndex=0;launcherRows()}
});
