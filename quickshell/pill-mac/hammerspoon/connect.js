// Wi-Fi and Bluetooth inside the Tray: what is near, and one click to join or connect.
let trayView="", netAsk="";
const netState={wifi:{},bluetooth:{}};
const connect=value=>send("connect",value);
function openNet(kind){
  trayView=kind;netAsk="";
  if(data.page==="tray")trayPaint();else send("open","tray");
  if(!data.private)connect({do:kind});
}
function netUpdate({kind,state}){
  netState[kind]=state;
  if(kind==="wifi"&&state.ask)netAsk=state.ask;
  else if(kind==="wifi"&&netAsk&&list(state.rows).some(r=>r.name===netAsk&&r.on))netAsk="";
  if(data.page==="tray"&&trayView===kind)trayPaint();
}
const netSwitch=(kind,on)=>'<button class="switch'+(on?" on":"")+'" role="switch" aria-checked="'+!!on+'" aria-label="'+quickLabels[kind]+'" data-action="netPower" data-value="'+kind+'"><i></i></button>';
const signal=n=>'<svg class="signal b'+n+'" viewBox="0 0 24 24" aria-label="Signal '+n+' of 3"><path d="M3 9.5a13 13 0 0 1 18 0"/><path d="M6.5 13.5a8 8 0 0 1 11 0"/><path d="M10 17.3a3 3 0 0 1 4 0"/></svg>';
function netRow(on,glyph,name,note,button,busy,extra=""){
  return '<div class="netRow'+(on?" on":"")+(busy?" busy":"")+'">'+glyph+'<span dir="auto">'+esc(name)+(note?"<small>"+note+"</small>":"")+'</span>'+(busy?"<em>…</em>":button)+extra+'</div>';
}
function wifiPage(){
  const s=netState.wifi, found=list(s.rows);
  const row=(r,i)=>{
    const wrong=s.failed===r.name?esc(s.error||""):"";
    const note=wrong||(r.on?"Connected":r.known?"Saved":r.work?"Work login":r.lock?"":"Open");
    const asking=netAsk===r.name&&!r.on;
    const button=r.on?btn("Leave","netLeave"):r.work&&!r.known?btn("Settings","settings","wifi"):asking?btn("Cancel","netJoin",i):btn("Join","netJoin",i);
    return netRow(r.on,signal(r.bars),r.name,note,button,s.busy===r.name,asking&&s.busy!==r.name?
      '<div class="netAsk"><input id="netPassword" type="password" autocomplete="off" placeholder="Password" aria-label="Password for '+esc(r.name)+'">'+btn("Join","netSend",i,"active")+'</div>':"");
  };
  return netHead("wifi",s.power,s.scanning)+
    (s.power===false?"<p>Wi-Fi is off.</p>":s.hidden?'<p>macOS hides the names. Allow Hammerspoon in Location Services.</p>'+btn("Allow","trayWifiName"):
      found.length?'<div class="netList">'+found.map(row).join("")+'</div>'+(s.scanning&&found.length<2?"<p>Looking for others…</p>":""):"<p>"+(s.scanning||!s.rows?"Looking for networks…":"No networks found.")+"</p>")+
    '<div class="row trayMore">'+btn("Wi-Fi settings","settings","wifi","quiet")+'</div>';
}
function bluetoothPage(){
  const s=netState.bluetooth, found=list(s.rows), near=list(s.near);
  const row=(r,verb,label)=>{
    const wrong=s.failed===r.id&&s.error!=="permission"?esc(s.error||""):"";
    return netRow(r.on,icon(/head|speaker|audio/i.test(r.type||"")?"Devices":"Bluetooth"),r.name,wrong||[r.on?"Connected":"",r.battery].filter(Boolean).map(esc).join(" · "),
      s.can===false?"":btn(label,"netDevice",verb+"|"+r.id),s.busy===r.id);
  };
  return netHead("bluetooth",s.power,s.scanning)+
    (s.error==="permission"?'<div class="netNote"><p>macOS blocks Bluetooth for Hammerspoon. Add it with + in Privacy &amp; Security → Bluetooth, once.</p>'+btn("Open settings","settings","bluetoothAccess")+'</div>':s.error&&!s.failed?"<p>"+esc(s.error)+"</p>":"")+
    (s.can===false?"<p>To connect from here: brew install blueutil</p>":"")+
    (s.power===false?"<p>Bluetooth is off.</p>":
      (found.length?'<div class="netList">'+found.map(r=>row(r,r.on?"disconnect":"connect",r.on?"Disconnect":"Connect")).join("")+'</div>':"<p>"+(s.rows?"No paired devices.":"Reading devices…")+"</p>")+
      (near.length?'<h4>Near you</h4><div class="netList">'+near.map(r=>row(r,"pair","Pair")).join("")+'</div>':s.near&&!s.scanning?"<p>Nothing new found. Put the device in pairing mode, then search again.</p>":"")+
      (s.can===false?"":btn(s.scanning?"Searching…":"Find new devices","netNearby","","quiet")))+
    '<div class="row trayMore">'+btn("Bluetooth settings","settings","bluetooth","quiet")+'</div>';
}
function netHead(kind,power,scanning){
  return '<div class="netHead">'+btn("‹ Tray","netBack","","quiet")+'<strong>'+quickLabels[kind]+'</strong>'+
    (kind==="wifi"?btn(scanning?"…":"↻","netScan","","quiet","Search again"):"")+netSwitch(kind,power)+'</div>';
}
function netPage(){
  return data.private?'<div class="netHead">'+btn("‹ Tray","netBack","","quiet")+'</div><p>Private</p>':trayView==="wifi"?wifiPage():bluetoothPage();
}
function netAction(a,v){
  const rows=list(netState.wifi.rows);
  if(a==="net"){openNet(v);return true}
  if(a==="netBack"){trayView="";trayPaint();trayRefresh();return true}
  if(a==="netScan"){connect({do:"wifi"});return true}
  if(a==="netPower"){connect({do:v+"Power",on:!netState[v].power});return true}
  if(a==="netLeave"){connect({do:"leave"});return true}
  if(a==="netJoin"){
    const r=rows[v];
    if(r.lock&&(!r.known||netAsk===r.name)){netAsk=netAsk===r.name?"":r.name;trayPaint();root.querySelector("#netPassword")?.focus()}
    else connect({do:"join",name:r.name});
    return true;
  }
  if(a==="netSend"){
    const password=root.querySelector("#netPassword").value;
    if(password)connect({do:"join",name:rows[v].name,password});
    return true;
  }
  if(a==="netNearby"){connect({do:"nearby"});return true}
  if(a==="netDevice"){const [verb,id]=v.split("|");connect({do:verb,id});return true}
  return false;
}
root.addEventListener("keydown",e=>{
  if(e.target.id==="netPassword"&&e.key==="Enter"){e.preventDefault();root.querySelector("[data-action=netSend]")?.click()}
});
