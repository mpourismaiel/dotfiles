// What an accepted suggestion does to the page: the order of Tools and of the bar, and the
// view a page opens with. A button that is gone or new never breaks the order.
const assert=require("assert/strict"),{page}=require("./page.js");
const base={theme:"own",look:"editorial",bar:"capsules",openBar:"capsules",closedBar:"capsules",width:700,height:500,panel:{w:700,h:460},dock:{w:900,h:39,camera:185,labels:true,gap:8,x:0},
  layout:"capsules",spaces:[1],focused:1,apps:[],running:[],icons:[],extras:[],windows:[],desktops:[],tabs:[],contexts:[{name:"Job",account:"Work"}],battery:{level:80},volume:40,focus:{},routes:{},hints:[],entries:[],alerts:[],later:[],journal:{habits:[],memos:[]}};
function open(host){
  const {box,run}=page(host);
  let sent=0;
  return {run,
    show(name,changes=[],more={}){box.next={...base,page:name,suggest:{on:true,record:true,changes,next:null},...more};run("update(next)")},
    said(action){const out=box.sent.slice(sent).filter(m=>m.action===action).map(m=>m.value);sent=box.sent.length;return out},
    html:()=>run('root.innerHTML+root.querySelector("section").innerHTML+dock.innerHTML'),
    json:code=>JSON.parse(run("JSON.stringify("+code+")"))};
}
const move=(kind,name,before)=>({id:kind+":"+name,kind,name,before,title:name,why:"x"});
const p=open();
const names=()=>p.json("orderedTiles().map(t=>t[0])");
p.show("menu");
const now=names();
assert.equal(new Set(now).size,now.length);
const sorted=a=>[...a].sort();
for(const [changes,first] of [
  [[move("tools","Updates","Calendar")],["Updates","Calendar"]],
  [[move("tools","Updates","Calendar"),move("tools","Memos","Updates")],["Memos","Updates","Calendar"]],
  [[move("tools","Memos","Agenda")],["Calendar","Memos","Agenda"]],
  [[move("tools","Memos","Removed")],["Memos","Calendar"]],        // what it went before is gone
  [[move("tools","Removed","Calendar")],["Calendar","Agenda"]],    // the moved one is gone
  [[{kind:"tools"},null,"x",{kind:"dock",name:"Memos",before:"Calendar"}],["Calendar","Agenda"]]]){
  p.show("menu",changes);
  assert.deepEqual(names().slice(0,first.length),first);
  assert.deepEqual(sorted(names()),sorted(now),"every tile is still there");
}
// The page draws that order, and each tile still does the same thing.
p.show("menu",[move("tools","Updates","Calendar")]);
let html=p.run("menuPage()");
assert(html.indexOf('data-value="Updates"')<html.indexOf('data-value="calendar"')&&html.includes('data-action="toolOpen" data-value="Updates"'),"Tools draws the order");
// Tiles a host leaves out, hides or adds.
const linux=open({platform:"linux",tiles:[["Calendar","open","calendar"],["Clipboard","open","clipboard"],["Brand new","toolOpen","Brand"]]});
linux.show("menu",[move("tools","Clipboard","Calendar"),move("tools","Updates","Clipboard")],{hide:["Calendar"]});
assert.deepEqual(linux.json("orderedTiles().map(t=>t[0])").at(-1),"Brand new","a new tile keeps its own place");
assert(linux.json("orderedTiles().map(t=>t[0])").includes("Clipboard"));

// The bar. Every key stays on its side, once, and keeps what it opens.
const every=["clock","inbox","later","launcher","menu","tray","windows"];
const keys=()=>[...p.run('openBars[data.bar](dockKeys(dockNote()),dockNote())').matchAll(/data-action="dock" data-value="(\w+)"/g)].map(m=>m[1]);
const bars=p.json("Object.keys(openBars)").filter(b=>b!=="original");
const first=[move("dock","launcher","clock"),move("dock","tray","inbox"),move("dock","gone","clock")];
for(const bar of bars)for(const at of ["home","tray"]){
  p.show(at,[],{bar,openBar:bar});const was=keys();
  p.show(at,first,{bar,openBar:bar});
  assert.deepEqual(sorted(keys()),sorted(was),bar+" "+at+": the same keys");
}
p.show("tray",[]);assert.deepEqual(keys(),["launcher","windows","clock","inbox","later","tray","menu"],"as it always was");
p.show("tray",first);assert.deepEqual(keys(),["windows","clock","launcher","tray","inbox","later","menu"],"closer to the middle");

// The view a page opens with, and the one a visit ends in.
const persian={id:"view:calendar:persian",kind:"view",page:"calendar",value:"persian",title:"x",why:"x"};
p.said("viewed");
p.show("calendar",[persian]);assert.equal(p.run("jal"),true);
p.run("jal=false");p.show("calendar",[persian]);assert.equal(p.run("jal"),false,"what you pick by hand stays while the page is open");
p.show("idle",[persian]);assert.deepEqual(p.said("viewed"),["calendar:gregorian"]);
p.show("calendar",[persian]);assert.equal(p.run("jal"),true,"the next visit opens with it again");
p.show("idle",[persian],{private:true});assert.deepEqual(p.said("viewed"),[],"nothing in private mode");
p.show("done",[{kind:"view",page:"done",value:"Week"}]);assert.equal(p.run("period"),"Week");
p.show("inbox",[{kind:"view",page:"inbox",value:"Work"}]);assert.equal(p.run("inboxScope"),"Work");
p.show("done",[{kind:"view",page:"done",value:"Decade"},{kind:"view",page:"gone",value:"x"}]);assert.notEqual(p.run("period"),"Decade","a view that is gone");
p.show("inbox",[{kind:"view",page:"inbox",value:"Gone"}]);assert.equal(p.run("inboxScope"),"All","an account that is gone");

// The picture on the card. None for something this page does not know, so no card comes.
const mock=s=>{p.show("idle");p.said("suggestDrawn");p.run("suggestDraw("+JSON.stringify({...s,id:"i"})+")");return p.said("suggestDrawn")[0]};
for(const s of [move("tools","Updates","Calendar"),move("dock","tray","inbox"),persian,{kind:"view",page:"done",value:"Month"},{kind:"view",page:"inbox",value:"Work"},
  {kind:"look",part:"evening",value:"orbit"},{kind:"bar",part:"evening",value:"line"},{kind:"bar",part:"morning",value:"ink"}]){
  const {id,html}=mock(s);assert(id==="i"&&html.includes("Now")&&html.split("mockSide").length===3,JSON.stringify(s));
}
for(const s of [move("tools","Gone","Calendar"),move("dock","gone","clock"),{kind:"view",page:"calendar",value:"lunar"},{kind:"view",page:"agenda",value:"All"},
  {kind:"look",part:"evening",value:"gone"},{kind:"bar",part:"evening",value:"gone"},{kind:"other"}])assert.equal(mock(s).html,"",JSON.stringify(s));

// For you: answers, Undo and the switch say what they mean to the host.
p.run('lookShelf="For you"');
p.show("appearance",[persian],{suggest:{on:true,record:true,changes:[persian],next:{...move("tools","Updates","Calendar"),id:"tools:Updates"}}});
html=p.html();
for(const v of ["on","off","no:tools:Updates","try:tools:Updates","undo:view:calendar:persian"])assert(html.includes('data-action="suggest" data-value="'+v+'"'),v);
p.said("suggest");p.run('suggestAction("suggest","undo:view:calendar:persian");suggestAction("suggest","off")');
assert.deepEqual(p.said("suggest").map(x=>({...x})),[{do:"undo",id:"view:calendar:persian"},{do:"off"}]);
assert.equal(p.run('suggestAction("open","home")'),false);
p.show("appearance",[],{suggest:{on:false,record:false,changes:[],next:null}});assert(p.run("suggestPage()").includes("local.lua"),"it says how to turn the record on");
console.log("PASS suggestions on the page: order of Tools and "+bars.length+" bars, views, pictures, For you");
