// The clipboard page. Every key also has a button or a click.
let clips=[],clipState={},clipQuery="",clipIndex=-1,clipPicked=false;
const clipFound=()=>{
  const q=clipQuery.trim().toLowerCase();
  if(!q)return clips;
  const text=c=>(c.text+" "+(c.app||"")+(c.image?" image":"")).toLowerCase();
  const exact=clips.filter(c=>text(c).includes(q));
  // Letters in order match almost any long text, so they only fill an empty list.
  return exact.length?exact:clips.filter(c=>fuzzy(text(c),q));
};
function clipMark(text){
  const q=clipQuery.trim(), at=q?text.toLowerCase().indexOf(q.toLowerCase()):-1;
  if(at<0)return esc(text.slice(0,220));
  const from=Math.max(0,at-40);
  return (from?"…":"")+esc(text.slice(from,at))+"<mark>"+esc(text.slice(at,at+q.length))+"</mark>"+esc(text.slice(at+q.length,at+180));
}
const clipLine=c=>c.text.replace(/\s+/g," ").trim();
const clipWhen=at=>{const d=new Date(at*1000),t=pad(d.getHours())+":"+pad(d.getMinutes());return key(d)===key(new Date())?t:fmt(d,false,{day:"numeric",month:"short"})+" "+t};
function clipboardPage(){
  if(!data.capture)return "<h2>Clipboard history is off</h2>"+esc(words.clipboardOff);
  return '<div class="row clipTop"><input id="search" autocomplete="off" spellcheck="false" placeholder="Search history" aria-label="Search history" value="'+esc(clipQuery)+'">'+btn("Memos","toolOpen","Memos")+
    '<span id="clipTools"></span></div><div id="clipRows"></div><div id="clipPeek"></div>';
}
function clipOpened(){clips=[];clipState={};clipQuery="";clipIndex=-1;clipPicked=false}
function historyRows(payload){
  const kept=clipFound()[clipIndex]?.id;
  clipState=payload;clips=list(payload.rows);
  const at=clipFound().findIndex(c=>c.id===kept);
  // A new copy lands on top. Follow it unless another row was picked.
  if(!clipPicked)clipIndex=-1;else if(at>=0)clipIndex=at;
  clipDraw();
}
function clipDraw(){
  const box=root.querySelector("#clipRows");
  if(!box)return;
  const found=clipFound();let n=0;
  // Pins sit on top, but the newest copy is what you usually want.
  if(clipIndex<0)clipIndex=found.findIndex(c=>!c.pin);
  clipIndex=Math.max(0,Math.min(clipIndex,found.length-1));
  root.querySelector("#clipTools").innerHTML=(can("clipPause")?btn(clipState.paused?"Resume":"Pause","clip","pause",clipState.paused?"active":"",clipState.paused?"Start keeping copies again":"Keep nothing until you resume")+
    btn("Skip next","clip","skip",clipState.skipping?"active":"","Do not keep the next copy"):"")+btn("Clear","clip","clear","",can("clipPin")?"Clear everything that is not pinned":"Clear the whole history");
  box.innerHTML=found.map((c,i)=>{
    const digit=!c.pin&&n<9?++n:0, tone=/^#([0-9a-f]{3}|[0-9a-f]{6})$/i.test(c.text.trim())?c.text.trim():"";
    return '<div class="clipRow'+(i===clipIndex?" picked":"")+'" data-i="'+i+'">'+
      '<button class="clip" data-action="clip" data-value="copy" data-id="'+esc(c.id)+'">'+(c.image?'<img alt="" src="'+pic(c.image)+'"><span>'+esc(c.size||"Image")+'</span>':
        (tone?'<i style="background:'+tone+'"></i>':"")+'<span dir="auto">'+(c.files?"▤ ":"")+clipMark(clipLine(c))+'</span>')+'</button>'+
      btn("×","clip","delete","clipSide","Delete").replace("<button",'<button data-id="'+esc(c.id)+'"')+
      (can("clipPin")?btn(icon("Pin"),"clip","pin","clipSide"+(c.pin?" on":""),c.pin?"Unpin":"Pin").replace("<button",'<button data-id="'+esc(c.id)+'"'):"")+
      '<kbd>'+(c.pin?words.key+esc(c.pin.toUpperCase()):digit?words.key+digit:"")+'</kbd></div>';
  }).join("")||"<p>"+(clips.length?"No matches.":clipState.paused?"Paused. Nothing is kept until you resume.":"Nothing copied yet.")+"</p>";
  clipPeek();
}
function clipPeek(){
  const c=clipFound()[clipIndex], box=root.querySelector("#clipPeek");
  if(!box)return;
  root.querySelectorAll(".clipRow").forEach((r,i)=>r.classList.toggle("picked",i===clipIndex));
  box.innerHTML=!c?"":(c.image?'<img alt="" src="'+pic(c.image)+'">':'<pre dir="auto">'+esc(c.text)+(c.long>c.text.length*4||c.text.length>=3990?"…":"")+'</pre>')+
    '<small>'+[c.app&&esc(c.app),c.at&&clipWhen(c.at),c.count>1&&Number(c.count)+" copies",c.files?Number(c.files)+(c.files>1?" files":" file"):!c.image&&c.text.length<3990&&c.text.length+" characters"].filter(Boolean).join(" · ")+
    '<em>'+words.clipKeys+'</em></small>';
}
const clipDo=(verb,c)=>send("clip",{do:verb,id:c?.id});
function clipClick(verb,id,e){
  if(verb==="copy"&&e.altKey&&can("clipPaste"))verb=e.shiftKey?"plain":"paste";
  clipDo(verb,{id});
}
root.addEventListener("mousemove",e=>{
  // Only a real move picks a row. Scrolling under a still pointer must not.
  if(!e.movementX&&!e.movementY)return;
  const row=e.target.closest?.(".clipRow");
  if(row&&+row.dataset.i!==clipIndex){clipIndex=+row.dataset.i;clipPicked=true;clipPeek()}
});
function clipKey(e){
  if(data.page!=="clipboard"||data.private||!data.capture)return false;
  const found=clipFound(), c=found[clipIndex], done=()=>{e.preventDefault();return true};
  // The key's place, not its letter, so a Persian layout works too.
  const digit=/^(Digit|Numpad)([1-9])$/.exec(e.code)?.[2], letter=/^Key([A-Z])$/.exec(e.code)?.[1].toLowerCase();
  if(digit&&!e.ctrlKey&&(e.metaKey||e.altKey)){
    const row=found.filter(x=>!x.pin)[digit-1];
    if(row)clipDo(e.altKey&&can("clipPaste")?(e.shiftKey?"plain":"paste"):"copy",row);
    return done();
  }
  if(e.key==="Backspace"&&e.altKey){
    if(e.metaKey)clipDo(e.shiftKey?"clearAll":"clear");else if(c)clipDo("delete",c);
    return done();
  }
  if(letter==="p"&&e.altKey&&!e.metaKey&&can("clipPin")){if(c)clipDo("pin",c);return done()}
  if(letter&&e.metaKey&&!e.altKey&&!e.ctrlKey&&!e.shiftKey){
    const pinned=clips.find(x=>x.pin===letter);
    if(pinned){clipDo("copy",pinned);return done()}
    return false;
  }
  if(e.key==="ArrowDown"||e.key==="ArrowUp"){
    clipIndex=e.metaKey?(e.key==="ArrowDown"?found.length-1:0):(clipIndex+(e.key==="ArrowDown"?1:-1)+found.length)%Math.max(1,found.length);
    clipPicked=true;clipPeek();root.querySelector(".clipRow.picked")?.scrollIntoView({block:"nearest"});
    return done();
  }
  if(e.key==="Enter"&&!e.target.closest?.("button")){if(c)clipDo(e.altKey&&can("clipPaste")?(e.shiftKey?"plain":"paste"):"copy",c);return done()}
  if(e.key==="Escape"&&clipQuery){clipQuery="";clipIndex=-1;clipPicked=false;root.querySelector("#search").value="";clipDraw();return done()}
  return false;
}
