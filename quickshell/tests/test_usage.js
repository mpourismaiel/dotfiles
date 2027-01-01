// Offline test for ../pill/usage.js, what may reach the usage record, and for the card that
// stays in ../pill/Notifications.qml. Run it with: node tests/test_usage.js
const fs=require("fs"),vm=require("vm"),assert=require("assert");
const read=f=>fs.readFileSync(__dirname+"/../pill/"+f,"utf8");
const U={};vm.runInNewContext(read("usage.js").replace(".pragma library",""),U);
const same=(got,want,why)=>assert.deepStrictEqual(JSON.parse(JSON.stringify(got)),want,why);

// Names of apps. A site that a browser installed has its address in the window class.
assert.equal(U.appName("Firefox","firefox"),"Firefox");
for(const c of ["org.kde.dolphin","google-chrome","chromium-browser","brave-browser","steam_app_440","Some App"])assert.equal(U.appName("",c),c);
for(const c of ["chrome-mail.example.com__-Default","brave-example.com__inbox-Default","crx_abcdef","msedge-_abcdef-Default","chrome-abcdefgh-Default","https://x"])assert.equal(U.appName("",c),"Web app",c);
assert.equal(U.appName("",""),"");

// A call, and what only looks like one.
const mic={"media.class":"Stream/Input/Audio","application.name":"Meeting app"};
assert(U.isCall(mic));
for(const p of [null,{},{"media.class":"Audio/Source"},{"media.class":"Stream/Output/Audio"},{...mic,"stream.monitor":"true"},{...mic,"stream.capture.sink":true},{...mic,"resample.peaks":"true"},{...mic,"node.passive":true},
  {...mic,"node.name":"capture.rnnoise_source"},{...mic,"application.name":"quickshell"},{...mic,"node.name":"ee_sie_level"},{...mic,"media.name":"Peak detect"}])assert(!U.isCall(p),JSON.stringify(p));

// Panes: every number in MENUS.md has a name, and the finder's three are right.
const numbers=[...read("MENUS.md").matchAll(/^\| (\d+) \|/gm)].map(m=>+m[1]);
assert(numbers.length>20);for(const n of numbers)assert.notEqual(U.pane(n),"other","menu "+n+" has no name");
same([6,22,19,25,11,13,99].map(U.pane),["calendar","clock","habits","menu","games","settings","other"]);

// Controls: the name, and one word only where that word is from a fixed few.
same(U.action("quick","sound",40),{action:"quick",detail:"sound"});
same(U.action("quick","wifi","on"),{action:"quick",detail:"wifi"});
// The page asks for these by itself when the Tray opens. That is not use.
for(const [a,v,c] of [["quick","sound"],["quick","wifi",null],["utility","Devices"],["summary",{period:"Week"}],["fit",{w:600,h:300}],["suggestDrawn",{id:"x"}]])assert.equal(U.action(a,v,c),null,a);
same(U.action("viewed","calendar:persian"),{action:"viewed",detail:"calendar:persian"});
same(U.action("viewed","done:All time"),{action:"viewed",detail:"done:All time"});
for(const v of ["agenda:x","calendar:https://SECRET","calendar:",null,{a:1}])assert.equal(U.action("viewed",v),null);
same(U.action("suggest",{do:"try",id:"tools:SECRET"}),{action:"suggest",detail:"try"});
same(U.action("focusMode",{kind:"quiet",minutes:25}),{action:"focusMode",detail:"quiet"});
same(U.action("clip",{do:"copy",id:"SECRET"}),{action:"clip",detail:"copy"});
same(U.action("org",{action:"toggle",ws:"SECRET",pos:4}),{action:"org",detail:"toggle"});
same(U.action("tool","Clocks"),{action:"tool",detail:"Clocks"});
same(U.action("pin",null),{action:"pin"});
for(const [a,v] of [["launchPath","SECRET.desktop"],["textCopy","SECRET text"],["join",{link:"https://SECRET"}],["window",7],["findCity","SECRET"],["city","3"],["save",[{title:"SECRET"}]],
  ["journal",{memos:["SECRET"]}],["connect",{do:"join",name:"SECRET",password:"SECRET"}],["openAlert",{ids:["SECRET"]}],["appAction",{id:"SECRET",action:"SECRET"}],["tool","SECRET words here"],["favorite",{id:"SECRET",on:true}]]){
  const row=U.action(a,v);assert(!JSON.stringify(row).includes("SECRET"),a);
  if(["findCity","city","save","journal","connect"].includes(a))assert.equal(row,null,a);else same(row,{action:a});
}

// Tasks: what was done and how far from its day, never the title or the amount.
const t=(title,date,done,kind="task")=>({title,date,done,kind,amount:-5});
same(U.changes([t("SECRET","2026-12-26",false)],[t("SECRET","2026-12-26",true)],"2026-12-28"),[{task:"done",kind:"task",due:-2}]);
same(U.changes([t("a","2026-12-28",true)],[t("a","2026-12-28",false)],"2026-12-28"),[{task:"undone",kind:"task",due:0}]);
same(U.changes([],[t("a","2027-01-02",false)],"2026-12-28"),[{task:"add",kind:"task",due:5}]);
same(U.changes([t("a","2026-12-28",false),t("a","2026-12-28",false)],[t("a","2026-12-28",false)],"2026-12-28"),[{task:"remove",kind:"task",due:0}]);
same(U.changes([t("a","",false,"finance")],[],"2026-12-28"),[{task:"remove",kind:"finance"}]);
same(U.changes([t("a","2026-12-28",false)],[t("a","2026-12-28",false)],"2026-12-28"),[]);

// A meeting to join is on.
const now=new Date("2026-12-28T10:30:00").getTime(),m={joinLink:"x",startKey:"2026-12-28",startTime:"10:00",endKey:"2026-12-28",endTime:"11:00"};
assert(U.meetingOn([m],now)&&!U.meetingOn([m],now+1800000)&&!U.meetingOn([m],now-1800001));
for(const e of [{...m,joinLink:""},{...m,allDay:true},{...m,status:"cancelled"},{...m,startTime:"06:00",endTime:"20:00"}])assert(!U.meetingOn([e],now));
assert(!U.meetingOn(null,now));
same(["Stop by midnight","Start by 10:00","No meetings 14:00 to 16:00","  É!"].map(U.slug),["stop-by-midnight","start-by-10-00","no-meetings-14-00-to-16-00",""]);

// The card that stays. The functions are taken out of the QML and run on a plain object.
const qml=read("Notifications.qml"),names=["drop","closePopup","dismiss","dismissAll","dropLocal","drawn","timeoutFor","postLocal","invoke"];
const take=(n,text=qml)=>{const at=text.indexOf("\n    function "+n+"(");assert(at>0,n);let i=text.indexOf("{",at),deep=0;for(;;i++){if(text[i]==="{")deep++;if(text[i]==="}"&&!--deep)break}return text.slice(at,i+1)};
const box={NotificationUrgency:{Critical:2},root:{active:[],remaining:{},stamps:{},_shown:{},_localSeq:0,tick:0,held:false,defaultTimeoutMs:5000,popped(){}}};
vm.runInNewContext(names.map(n=>take(n)).join("\n")+"\n"+names.map(n=>"root."+n+"="+n).join(";"),box);
const N=box.root,log=[];
const post=()=>N.postLocal({tag:"habits",keep:true,summary:"s",onClick:()=>log.push("open"),whenShown:()=>log.push("shown"),whenClosed:()=>log.push("closed")});
post();let card=N.active[0];
assert.equal(N.timeoutFor(card),0,"no countdown");assert.equal(card.urgency,1,"and no alarm");
N.postLocal({summary:"other"});assert.equal(N.timeoutFor(N.active[0]),5000);N.drawn(N.active[0]);same(log,[]);
N.drawn(card);N.drawn(card);same(log,["shown"],"once");
N.dismiss(card);same(log.splice(0),["shown","closed"]);
post();N.invoke(N.active[0],N.active[0].actions[0]);same(log.splice(0),["open"],"a click is not a close");
post();N.dropLocal("habits");N.dropLocal("habits");same(log,[]);assert(!N.active.some(n=>n.tag));
post();N.dismissAll(true);same(log,[],"a screen share is nobody's answer");
post();post();assert.equal(N.active.length,1);N.dismissAll();same(log.splice(0),["closed"]);

// The card of a suggestion, from WebPill.qml, on the same pretend deck: what each way out answers.
const web=read("WebPill.qml");
const sug={asking:false,notifs:N,said:[],say:x=>sug.said.push(x.answer),call:(n,d)=>sug.said.push(n+" "+d),show:p=>sug.said.push("show "+p)};
vm.runInNewContext("with(sug){"+take("ask",web)+take("unask",web)+";sug.ask=ask;sug.unask=unask}",{sug});
const asked=()=>{N.active=[];sug.said=[];sug.ask("Title","Why");assert(sug.asking);const n=N.active[0];assert(n.keep&&n.summary==="Title"&&n.actions.map(a=>a.text).join()==="Open,Try it,No");N.drawn(n);return n};
for(const [i,want] of [[0,"shown,closed,openShelf For you,show appearance"],[1,"shown,try"],[2,"shown,no"]]){const n=asked();N.invoke(n,n.actions[i]);assert.equal(sug.said.join(),want);assert(!sug.asking)}
N.dismiss(asked());assert.equal(sug.said.join(),"shown,closed","the × is no answer");
asked();sug.unask();assert(!sug.asking&&!N.active.length);assert.equal(sug.said.join(),"shown","taken down by private mode");

console.log("PASS usage: names without titles, calls, controls, tasks, meetings, and the card that stays");
