// Names of networks, devices, windows, files, mail and meetings come from other
// people. This draws every page twice, with plain names and with names full of
// quotes and brackets. Both must give the same elements and the same attributes,
// and each name must come back unchanged. It runs in Node with a pretend page.
const fs=require("fs"),vm=require("vm"),assert=require("assert/strict");
const {order,script}=require("./bundle.js");
let on={platform:"mac"};

// A pretend element: it keeps what is written to it and swallows the rest.
function element(){
  const kept={},children={};
  return new Proxy(function(){},{
    get(_,k){
      if(k in kept)return kept[k];
      if(k===Symbol.toPrimitive)return()=>"";
      if(k===Symbol.iterator)return function*(){};
      if(k==="querySelectorAll"||k==="getAnimations")return()=>[];
      if(k==="closest"||k==="then")return k==="then"?undefined:()=>null;
      if(k==="getContext")return kind=>kind==="2d"?element():null;
      if(k==="matches"||k==="contains")return()=>false;
      if(k==="querySelector")return s=>children[s]??=element();
      if(["clientWidth","clientHeight","width","height"].includes(k))return 0;
      return children[k]??=element();
    },
    set(_,k,v){kept[k]=v;return true},
    apply:()=>element(),construct:()=>element()
  });
}
function page(){
  const parts={},document=element();
  document.querySelector=s=>parts[s]??=element();
  document.querySelectorAll=()=>[];
  document.createElement=()=>element();
  document.fonts={ready:{then(){}},load:()=>({then(){}})};
  const box={console,document,sent:[],Intl,URL,CSS:{escape:s=>s},
    matchMedia:()=>({matches:true,addEventListener(){}}),setInterval(){},setTimeout(){},clearTimeout(){},
    requestAnimationFrame(){},cancelAnimationFrame(){},addEventListener(){},getComputedStyle:()=>({getPropertyValue:()=>"#101010"}),
    devicePixelRatio:1,innerWidth:1600,Image:element(),Path2D:element(),OffscreenCanvas:element(),ImageData:element(),
    MutationObserver:class{observe(){}},ResizeObserver:class{observe(){}},IntersectionObserver:class{observe(){}unobserve(){}disconnect(){}},FormData:class{}};
  box.window=box.self=box;
  box.webkit={messageHandlers:{pill:{postMessage:m=>box.sent.push(m)}}};
  vm.createContext(box);vm.runInContext(script(on),box,{filename:"joined Pill scripts"});
  return {box,run:code=>vm.runInContext(code,box)};
}
// What a browser would build: each tag with its attributes, and the text between.
const plain=s=>s.replace(/&(amp|lt|gt|quot|#39);/g,(_,e)=>({amp:"&",lt:"<",gt:">",quot:'"',"#39":"'"})[e]);
function read(html){
  const shape=[],words=[];let i=0;
  while(i<html.length){
    if(html[i]!=="<"){const n=html.indexOf("<",i),text=html.slice(i,n<0?html.length:n);if(text.trim())words.push(plain(text));i=n<0?html.length:n;continue}
    let m=/^<(\/?[a-z][a-z0-9]*)/i.exec(html.slice(i,i+40));
    assert(m,"a stray < in: "+html.slice(i,i+80));
    i+=m[0].length;const names=[];
    for(;;){
      m=/^\s*(?:([^\s"'<>\/=]+)(?:\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s"'<>]+)))?|(\/?>))/.exec(html.slice(i));
      assert(m,"a broken tag near: "+html.slice(i,i+80));
      i+=m[0].length;if(m[5])break;
      names.push(m[1]);const value=m[2]??m[3]??m[4];if(value)words.push(plain(value));
    }
    shape.push(m&&names.length?names.join(" "):"-");
  }
  return {shape:shape.join("\n"),words};
}

const pages=["idle","home","clock","tray","menu","launcher","windows","weather","appearance","calendar","meeting","finance","agenda","inbox","clipboard","emoji","done",
  "tools:Habits","tools:Clocks","tools:Memos","tools:Devices","tools:Shelf","tools:Capture","tools:Voice","tools:Activity","tray:wifi","tray:ask","tray:bluetooth"];
function draw(word){
  const {box,run}=page(),out={};
  box.x=name=>name+word;
  // Everything a host can send that holds text from somewhere else.
  run(`var now=new Date();now.setHours(12,0,0,0);var today=key(now),T=+now;
    remote={labels:[x("Work"),x("Home")],web:[],connector:"signin",connectorLabel:x("Work"),
      mail:{status:"ready",inboxes:[{label:x("Work"),unread:2,messages:[{subject:x("Subject"),sender:x("Sender"),unread:true}]}]},
      calendar:{status:"ready",connected:[x("Work")],events:[{uid:"1",account:x("Work"),title:x("Meeting"),location:x("Room"),room:x("F9.Room"),notes:x("Notes"),link:"https://meet.example.com/"+encodeURIComponent(x("a")),start:T+1,end:T+3e6},
        {uid:"2",account:x("Home"),title:x("Holiday"),allDay:true,start:T,end:T+864e5}]}};
    orgTasks=[{ws:x("Work"),kind:"task",title:x("Org task"),date:today,pos:1}];
    trayState={sound:{level:40},wifi:{text:x("Network")},bluetooth:{on:true,text:x("Headphones")}};
    utilityResult={Devices:{text:x("Result"),devices:[{kind:"Output",name:x("Speaker"),active:true,mutable:true},{kind:"Input",name:x("Mic"),active:true,mutable:true}]},
      Player:{text:x("Song")},Shelf:{items:[{label:x("File"),minutes:3}]},Capture:{file:"/v/"+x("Recording").replaceAll("/","")},Voice:{transcript:x("Spoken")},
      Activity:{items:[{ws:x("Work"),name:x("Run"),status:x("busy")}]}};
    netState.wifi={power:true,rows:[{name:x("Network"),bars:3,lock:true},{name:x("Cafe"),bars:1,on:true}],failed:x("Cafe"),error:x("Refused")};
    netState.bluetooth={power:true,can:true,error:x("Failed"),rows:[{id:x("aa"),name:x("Headphones"),type:x("audio"),battery:x("80%")}],near:[{id:x("bb"),name:x("Keyboard")}]};
    launchApps=[{name:x("Editor"),path:x("/apps/editor"),actions:[{id:x("new"),name:x("New window")}]}];launchSaved=HOST.platform==="linux"?{favorites:[x("/apps/editor")],pinned:[]}:null;launchIcons={[x("/apps/editor")]:x("data:image/png;base64,AA")};
    weather={city:x("Town"),report:{timezone:x("zone"),current:{temperature_2m:9,weather_code:1,apparent_temperature:7,relative_humidity_2m:x("4"),wind_speed_10m:x("6"),time:x("2026-12-26T09:30")},
      daily:{time:[today],temperature_2m_max:[9],temperature_2m_min:[1],weather_code:[1],sunrise:[x("2026-12-26T07:30")],sunset:[x("2026-12-26T17:30")]}}};
    var state={theme:"own",look:"editorial",bar:"capsules",openBar:"capsules",closedBar:"capsules",width:700,height:500,panel:{w:700,h:460},dock:{w:900,h:39,camera:185,labels:true,gap:8,x:0},
      spaces:[1,2],focused:1,apps:[x("Editor"),x("Player")],running:[1,0],icons:["",x("data:image/png;base64,AA")],extras:[{name:x("Other"),icon:x("data:image/png;base64,AA")}],
      windows:[{id:4,app:1,title:x("Window"),desktop:x("Desktop 1"),spaces:[1]}],desktops:[{id:1,regular:true,account:x("Work")},{id:2,regular:true}],
      tabs:[{id:x("t"),title:x("Tab"),account:x("Work")}],contexts:[{name:x("Work"),account:x("Work")},{name:x("Home"),account:x("Home")}],orgEnabled:{workspaces:[x("Work")],projects:{[x("Project")]:x("Work")}},
      battery:{level:80},volume:40,capture:true,focus:{},routes:{[x("Chat")]:"All"},hints:[{id:x("hint"),name:x("Habit"),why:x("Why")}],
      entries:[{kind:"task",title:x("Task"),date:today},{kind:"task",title:x("Finished"),date:today,done:true,completed:T},{kind:"finance",title:x("Lunch"),amount:-4,currency:x("EUR"),date:today},{kind:"meeting",title:x("Local"),date:today,time:"12:30",endTime:"13:00",account:x("Work")}],
      alerts:[{id:x("1"),app:x("Chat"),title:x("Person"),text:x("Message"),opens:x("Reply"),at:T/1000},{id:"2",app:x("Chat"),title:x("Person"),text:x("Earlier"),opens:"Open",at:T/1000}],
      later:[{id:"3",app:x("Mail"),title:x("Saved"),text:x("Text"),at:T/1000}],alertIcons:{[x("Chat")]:x("data:image/png;base64,AA")},
      journal:{habits:[{name:x("Read"),days:{[today]:1}}],memos:[x("Memo"),{text:x("Note"),at:T,meeting:{title:x("Meeting"),start:T+1}}],plans:[{id:1,title:x("Rent"),amount:x("5"),currency:x("EUR"),repeat:x("Monthly"),date:today}]}};`);
  for(const layout of ["capsules","dashboard"])for(const name of pages){
    const [p,more]=name.split(":");
    box.next=[p,layout];
    run(`trayView="";netAsk="";launchQuery=${JSON.stringify(p==="launcher"?"e"+word:"")};viewedMeeting=synced()[0];`);
    if(p==="tools")run(`tool="${more}"`);
    run(`update({...state,page:next[0],layout:next[1]});`);
    if(p==="tray"&&more)run(`trayView="${more==="ask"?"wifi":more}";netAsk=${more==="ask"?'x("Network")':'""'};render()`);
    if(p==="clipboard")run(`historyRows({rows:[{id:x("c"),text:x("Copied"),app:x("Editor"),at:T/1000,count:2,pin:"b"},{id:"d",text:"i",image:x("data:image/png;base64,AA"),size:x("4 × 4"),at:T/1000}]})`);
    if(p==="done")run(`report({period,rows:[{name:x("repo"),workspace:x("Work"),count:2,branches:1,added:2,removed:1,largest:[{title:x("Commit"),repo:x("repo"),lines:3}]}]})`);
    if(p==="weather")run(`weatherChoices({names:[x("Town")]})`);
    if(p==="calendar")for(const m of ["Register","Forecast","Balances","Plans"]){run(`mode="${m}";update({...state,page:"finance",layout:next[1]})`);out[layout+" finance "+m]=run(`String(root.querySelector("section").innerHTML)`)}
    const html=run(`[root.innerHTML,p=>p].slice(0,1).concat(["section","#code","#places","#clipRows","#clipPeek","#launchRows","footer"].map(s=>root.querySelector(s).innerHTML),document.querySelector("#code").innerHTML,dock.innerHTML).filter(s=>typeof s==="string").join("")`);
    out[layout+" "+name]=html;
  }
  for(const p of ["idle","home"]){
    box.next=p;
    run(`update({...state,page:next,layout:"capsules",bar:"satellites",live:x("Recording")})`);
    out["satellites "+p]=run("dock.innerHTML");
  }
  return out;
}
const kind="plain",odd=` "a='b' <i c=d>&amp; \`e\` </button>`;
let names=0,count=0;
for(on of [{platform:"mac"},{platform:"linux",regions:true,off:["mail","clipPause","clipPin","clipPaste","players","focusModes","routes"],tools:["Clocks","Memos","Devices"]}]){
  const calm=draw(kind),rough=draw(odd);
  for(const [name,html] of Object.entries(calm)){
    const a=read(html),b=read(rough[name]);
    assert.equal(b.shape,a.shape,on.platform+" "+name+": a name changed the page");
    names+=b.words.filter(w=>w.includes(odd)).length;count++;
    // Nothing on a Linux page may speak of a Mac.
    if(on.platform==="linux"&&!/tools:(Shelf|Capture|Voice|Activity)/.test(name))
      assert.doesNotMatch(a.words.join("|"),/\bMac\b|macOS|Hammerspoon|Spotlight|Finder|Mission Control|Apple|local\.lua|System Settings|[⌘⌥]/,name);
  }
}
assert(names>600,"the odd names are missing from the pages: "+names);
const {box,run}=page();
assert.equal(run(`pic("https://example.com/a.png")+pic("javascript:1")+pic("data:text/html,a")+pic(null)`),"","only pictures sent as data are drawn");
assert.equal(run(`pic("data:image/png;base64,AA")`),"data:image/png;base64,AA");
assert.deepEqual(read(run(`btn("Join","netJoin",'a"b',"c","d'e<f")`)).words,["c","netJoin",'a"b',"d'e<f","Join"]);
console.log("PASS · "+count+" pages keep "+names+" odd names as text ("+order.length+" scripts)");
