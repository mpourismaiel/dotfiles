// Changes that fit how this person works. suggestions.py finds them in the usage record, a
// card asks, and only Try it applies one. data.suggest comes from the host:
//   {on, record, changes: [suggestion…], next: suggestion or null}
// A suggestion is {id, kind, title, why} and what it does:
//   tools, dock   name goes before another one, in Tools or on its side of the open bar
//   view          page opens with value
//   look, bar     value is picked when part of the day starts. The host does that.
// What was accepted is kept as these small steps and never as a whole order. So a button
// that is gone is passed over, a new one shows in its own place, and any step can be undone.
const suggestMade=kind=>list(data.suggest?.changes).filter(c=>c&&c.kind===kind);
function suggestOrder(names,steps){
  const out=[...names];
  for(const {name,before} of steps){
    const from=out.indexOf(name);
    if(from<0)continue;
    out.splice(from,1);
    out.splice(Math.max(0,out.indexOf(before)),0,name); // What it went before is gone: first.
  }
  return out;
}
// The keys on each side of the open bar, from the middle of the screen outwards.
const dockSides=[["clock","windows","launcher"],["inbox","later","tray","menu"]];
const dockOrder=(steps=suggestMade("dock"))=>Object.fromEntries(dockSides.flatMap(side=>{
  const now=suggestOrder(side,steps.filter(s=>side.includes(s.name)));
  return side.map((place,i)=>[place,now[i]]);
}));
function orderedTiles(steps=suggestMade("tools")){
  const names=toolTiles.map(t=>t[0]);
  return suggestOrder(names,steps).map(n=>toolTiles[names.indexOf(n)]).filter(([name])=>shown(name));
}

// Pages with a view of their own. The view a visit ends in goes in the usage record.
const pageViews={
  calendar:{now:()=>jal?"persian":"gregorian",set:v=>{jal=v==="persian";cursor=date(selected)},all:()=>["gregorian","persian"]},
  done:{now:()=>period,set:v=>period=v,all:()=>["Week","Month","Quarter","Year","All time"]},
  inbox:{now:()=>inboxScope,set:v=>inboxScope=v,all:()=>["All",...list(data.contexts).map(c=>c.account)]}
};
function viewOpened(page){
  const change=suggestMade("view").findLast(c=>c.page===page);
  if(change&&pageViews[page]?.all().includes(change.value))pageViews[page].set(change.value);
}
function viewLeft(page){if(pageViews[page])send("viewed",page+":"+pageViews[page].now())}

// A small picture of now and after, made of the page's own icons and sketches. The card on
// the Mac is another page, so it gets this as HTML. Every name in it goes through esc.
const mockPair=(now,after,cls="",later="After")=>'<span class="mock '+cls+'"><span class="mockSide"><span class="mockName">Now</span>'+now+'</span><span class="mockSide"><span class="mockName">'+later+'</span>'+after+'</span></span>';
const mockKey=(glyph,on)=>'<span class="mockKey'+(on?" on":"")+'">'+icon(glyph)+'</span>';
function mockTools(s){
  const before=orderedTiles(), after=orderedTiles([...suggestMade("tools"),s]);
  const row=tiles=>Math.floor(tiles.findIndex(t=>t[0]===s.name)/4), to=row(after), from=Math.max(to+1,row(before));
  const grid=tiles=>'<span class="mockGrid">'+[to,from].map((r,i)=>(i&&from>to+1?'<span class="mockGap"></span>':"")+
    tiles.slice(r*4,r*4+4).map(([name,,,glyph=name])=>mockKey(glyph,name===s.name)).join("")).join("")+'</span>';
  return mockPair(grid(before),grid(after));
}
const dockGlyphs={launcher:"Search",windows:"Windows",clock:"Clock",inbox:"Mail",later:"Later",tray:"Tray",menu:"Launcher"};
function mockDock(s){
  const bar=steps=>{
    const at=dockOrder(steps), side=ids=>'<span class="mockWing">'+ids.map(id=>mockKey(dockGlyphs[at[id]],at[id]===s.name)).join("")+'</span>';
    return '<span class="mockBar">'+side([...dockSides[0]].reverse())+'<span class="mockCamera'+(HOST.camera===false?" none":"")+'"></span>'+side(dockSides[1])+'</span>';
  };
  return mockPair(bar(),bar([...suggestMade("dock"),s]),"tall");
}
const viewNames={persian:"Persian",gregorian:"Gregorian"}, viewName=v=>viewNames[v]||v;
function mockView(s){
  if(s.page==="calendar"){
    const today=new Date(), month=v=>{
      const j=v==="persian", first=shift(today,-((today.getDay()+(j?1:0))%7));
      return '<span class="mockMonth"><span>'+esc(fmt(today,j,{month:"long",year:"numeric"}))+'</span>'+Array.from({length:7},(_,i)=>{
        const d=shift(first,i);return '<i class="'+(key(d)===key(today)?"on":"")+'">'+day(d,j)+'</i>'}).join("")+'</span>';
    };
    return mockPair(month(s.value==="persian"?"gregorian":"persian"),month(s.value));
  }
  const views=pageViews[s.page], all=views?views.all():[], made=suggestMade("view").findLast(c=>c.page===s.page);
  const chips=v=>'<span class="mockChips">'+all.slice(0,5).map(x=>'<span class="'+(x===v?"on":"")+'">'+esc(x)+'</span>').join("")+'</span>';
  return mockPair(chips(made?made.value:s.page==="done"?"Quarter":"All"),chips(s.value),"tall");
}
const partStarts={morning:"06:00",afternoon:"12:00",evening:"18:00"};
function mockTime(s){
  const tile=s.kind==="look"?(id,time)=>'<span class="mockLook" data-theme="'+esc(id)+'"><b>'+esc(time)+'</b><span>'+esc(looks[id]?.[0]||id)+'</span></span>':
    id=>'<span class="mockShape">'+["closed","open"].map(form=>objects[id]?form==="open"?"":objectSketch(id):barSketch(id,form)).join("")+'<span>'+esc(bars[id]?.name||id)+'</span></span>';
  const now=s.kind==="look"?look:data.openBar||"capsules", from=partStarts[s.part]||"";
  return mockPair(tile(now,clock()),tile(s.value,from),"wide","From "+from);
}
function suggestMock(s){
  const draw={tools:mockTools,dock:mockDock,view:mockView,look:mockTime,bar:mockTime}[s?.kind];
  const known=s&&(s.kind==="look"?looks[s.value]:s.kind==="bar"?bars[s.value]:s.kind==="tools"?toolTiles.some(t=>t[0]===s.name):s.kind==="dock"?dockGlyphs[s.name]:s.kind==="view"?pageViews[s.page]?.all().includes(s.value):false);
  return draw&&known?draw(s):"";
}
// The host asks for the picture of a card. No picture means it can't be shown here.
function suggestDraw(s){send("suggestDrawn",{id:s.id,html:suggestMock(s)})}
function openShelf(name){lookShelf=name;shelfTop=0;if(data.page==="appearance")render()}

// Appearance > For you: what waits for an answer, what was changed, and the switch.
function suggestPage(){
  const s=data.suggest||{}, next=s.next, changes=list(s.changes);
  if(data.private)return '<div class="shelf"><div class="shelfList forYou"><p>Hidden in private mode.</p></div></div>';
  const empty=!s.record?esc(words.recordOff):!s.on?"Suggestions are off. What you accepted stays.":
    "Nothing to suggest now. Keep using the Pill, and a card asks when a change would fit.";
  return '<div class="shelf"><div class="shelfList forYou"><h4>Suggestions</h4><div class="segments">'+btn("On","suggest","on",s.on?"active":"")+btn("Off","suggest","off",s.on?"":"active")+'</div>'+
    (next?'<article class="suggestion"><strong>'+esc(next.title)+'</strong><p>'+esc(next.why)+'</p>'+suggestMock(next)+
      '<div class="answers">'+btn("No","suggest","no:"+next.id)+btn("Try it","suggest","try:"+next.id,"active")+'</div></article>':'<p>'+empty+'</p>')+
    (changes.length?'<h4>Changed for you · '+changes.length+'</h4>'+[...changes].reverse().map(c=>'<div class="madeChange"><span><strong>'+esc(c.title)+'</strong><small>'+esc(c.why)+'</small></span>'+
      btn("Undo","suggest","undo:"+c.id,"","Undo: "+c.title)+'</div>').join(""):"")+
    '<p class="quietNote">Found in your usage record, on this computer only. A change you refuse or undo is not suggested again.</p></div></div>';
}
function suggestAction(a,v){
  if(a!=="suggest")return false;
  const at=v.indexOf(":");
  send("suggest",at<0?{do:v}:{do:v.slice(0,at),id:v.slice(at+1)});
  return true;
}
