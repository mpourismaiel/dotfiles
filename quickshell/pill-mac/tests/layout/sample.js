// Sample data for the layout check. It runs after the real Pill scripts.
// ?bar= picks the open bar, or the closed one with page=idle.
// SIZES comes from ui.json. Query: ?look= &page= &layout= &tool= &q= &short= &shelf=
// &high=32 sets the height of the menu bar, &battery=10 the charge and &alerts=0 how many alerts there are.
// &hour=19 sets the clock (build.js). &play=0.4 freezes the easter egg at 40 percent.
// &suggest=tools shows that kind of suggestion, and &made=tools,dock what was accepted before.
const SUGGEST={
 tools:{id:"tools:Clipboard",kind:"tools",name:"Clipboard",before:"Calendar",title:"Clipboard first in Tools",why:"You open Clipboard most, so it could come first. You used it on 6 of 9 days."},
 dock:{id:"dock:tray",kind:"dock",name:"tray",before:"inbox",title:"Tray closer to the middle",why:"You open Tray more than what is beside it on the bar, on 7 of 9 days."},
 view:{id:"view:calendar:persian",kind:"view",page:"calendar",value:"persian",title:"Calendar opens in the Persian view",why:"You leave Calendar in this view almost every time, on 6 of 9 days."},
 done:{id:"view:done:Month",kind:"view",page:"done",value:"Month",title:"Done opens on Month",why:"You leave Done in this view almost every time, on 5 of 9 days."},
 look:{id:"look:evening:orbit",kind:"look",part:"evening",value:"orbit",title:"Orbit in the evening",why:"You picked it after 18:00 on 5 of 9 days. It could come by itself, and go again at 06:00."},
 bar:{id:"bar:evening:line",kind:"bar",part:"evening",value:"line",title:"Line bar in the evening",why:"You picked it after 18:00 on 5 of 9 days. It could come by itself, and go again at 06:00."},
 inbox:{id:"view:inbox:Work",kind:"view",page:"inbox",value:"Work",title:"Inbox opens on Work",why:"You leave Inbox in this view almost every time, on 6 of 9 days."}};
const ICONS=["data:image/svg+xml;base64,PHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHZpZXdCb3g9IjAgMCA2NCA2NCI+PHJlY3QgeD0iNCIgeT0iNCIgd2lkdGg9IjU2IiBoZWlnaHQ9IjU2IiByeD0iMTQiIGZpbGw9IiNlODYzMmIiLz48Y2lyY2xlIGN4PSIzMiIgY3k9IjMyIiByPSIxNSIgZmlsbD0ibm9uZSIgc3Ryb2tlPSIjZmZmIiBzdHJva2Utd2lkdGg9IjUiIHN0cm9rZS1saW5lY2FwPSJyb3VuZCIgc3Ryb2tlLWxpbmVqb2luPSJyb3VuZCIvPjxwYXRoIGQ9Ik0zMiAxN3EtOSAxNSAwIDMwTTE3IDMyaDMwIiBmaWxsPSJub25lIiBzdHJva2U9IiNmZmYiIHN0cm9rZS13aWR0aD0iNSIgc3Ryb2tlLWxpbmVjYXA9InJvdW5kIiBzdHJva2UtbGluZWpvaW49InJvdW5kIi8+PC9zdmc+","data:image/svg+xml;base64,PHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHZpZXdCb3g9IjAgMCA2NCA2NCI+PHJlY3QgeD0iNCIgeT0iNCIgd2lkdGg9IjU2IiBoZWlnaHQ9IjU2IiByeD0iMTQiIGZpbGw9IiM1YjU2ZDYiLz48cGF0aCBkPSJNMTggNDRWMjJsMTQgMTMgMTQtMTN2MjIiIGZpbGw9Im5vbmUiIHN0cm9rZT0iI2ZmZiIgc3Ryb2tlLXdpZHRoPSI1IiBzdHJva2UtbGluZWNhcD0icm91bmQiIHN0cm9rZS1saW5lam9pbj0icm91bmQiLz48L3N2Zz4=","data:image/svg+xml;base64,PHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHZpZXdCb3g9IjAgMCA2NCA2NCI+PHJlY3QgeD0iNCIgeT0iNCIgd2lkdGg9IjU2IiBoZWlnaHQ9IjU2IiByeD0iMTQiIGZpbGw9IiMyMzI4MmUiLz48cGF0aCBkPSJNMTggMjNsMTAgOS0xMCA5TTM0IDQyaDEzIiBmaWxsPSJub25lIiBzdHJva2U9IiNmZmYiIHN0cm9rZS13aWR0aD0iNSIgc3Ryb2tlLWxpbmVjYXA9InJvdW5kIiBzdHJva2UtbGluZWpvaW49InJvdW5kIi8+PC9zdmc+","data:image/svg+xml;base64,PHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHZpZXdCb3g9IjAgMCA2NCA2NCI+PHJlY3QgeD0iNCIgeT0iNCIgd2lkdGg9IjU2IiBoZWlnaHQ9IjU2IiByeD0iMTQiIGZpbGw9IiMyYjYzYzkiLz48cGF0aCBkPSJNMTcgMjBoMzB2MjBIMzBsLTggOHYtOGgtNXoiIGZpbGw9Im5vbmUiIHN0cm9rZT0iI2ZmZiIgc3Ryb2tlLXdpZHRoPSI1IiBzdHJva2UtbGluZWNhcD0icm91bmQiIHN0cm9rZS1saW5lam9pbj0icm91bmQiLz48L3N2Zz4="];
const D=(h,m=0,o=0)=>{const d=new Date();d.setDate(d.getDate()+o);d.setHours(h,m,0,0);return +d};
const K=o=>{const d=new Date();d.setDate(d.getDate()+o);return key(d)};
remote={labels:["Personal","Work","Studio"],web:[],mail:{status:"ready",inboxes:[
 {label:"Personal",unread:2,messages:[{subject:"Your train ticket for Tuesday",sender:"Rail Europe",unread:true}]},
 {label:"Work",unread:4,messages:[{subject:"Sprint notes and next steps",sender:"Rosa P.",unread:true},{subject:"Garden show checklist",sender:"Alex T."}]},
 {label:"Studio",unread:0,messages:[]}]},
 calendar:{status:"ready",connected:["Personal","Work","Studio"],events:[
 {uid:"1",account:"Work",location:"Hq-North-F9.Maple (8 seats, Screen)",room:"F9.Maple",title:"Product design sync",start:D(9,48),end:D(10,15),link:"https://meet.example.com/a",conference:true},
 {uid:"2",account:"Studio",title:"Engineering weekly",start:D(13),end:D(13,45),link:"https://meet.example.com/b",conference:true},
 {uid:"3",account:"Personal",title:"Dinner with Sam",start:D(20),end:D(22)},
 {uid:"4",account:"Work",title:"Roadmap review",start:D(11,0,3),end:D(12,0,3)},
 {uid:"5",account:"Studio",title:"Demo",start:D(15,0,-4),end:D(16,0,-4)},
 {uid:"6",account:"Personal",title:"Boxing Day",start:D(0),end:D(24),allDay:true}]}};
orgTasks=[{ws:"Work",kind:"task",title:"Ship recipe filters",date:K(0),done:false,pos:1},{ws:"Studio",kind:"task",title:"Review onboarding copy",date:K(0),done:true,completed:D(9),pos:2},{ws:"Personal",kind:"task",title:"Renew passport",date:K(5),done:false,pos:3},{ws:"Work",kind:"task",title:"Fix the export bug",date:K(-1),done:false,pos:4}];
// Firefox is not among them: with contexts it shows tabs and mail. &app=1 picks it.
const WINDOWS=[[2,"Rosa P.",1,true],[3,"~/recipes",2],[3,"A long running job with a title that says far too much about the folder that it runs in — zsh",3],[1,"Front page",1]].map(([app,title,n,active],i)=>({id:i+1,app,title,desktop:"Desktop "+n,spaces:[n],minimized:i===2,active:!!active}));
const base={windows:WINDOWS,desktops:[1,2,3,4].map(id=>({id,regular:true})),selectedApp:+(new URLSearchParams(location.search).get("app")||3),theme:"ember",spaces:[1,2,3,4],focused:2,apps:["Firefox","Messages","Terminal","Discord"],running:[1,2,1,0],icons:ICONS,battery:{level:82,source:"Battery"},volume:46,capture:true,meetingZone:"America/New_York",contexts:[{name:"Personal",account:"Personal"},{name:"Work",account:"Work"},{name:"Studio",account:"Studio"}],focus:{},
 entries:[{kind:"finance",date:K(0),title:"Groceries",amount:-42.5,currency:"EUR"},{kind:"task",date:K(0),title:"Call the bank",done:false},{kind:"task",date:K(-2),title:"Send the invoice",done:false}],
 alerts:[{app:"Discord",title:"Rosa P.",text:"The new build is on staging, can you take a look before lunch?",id:1,index:1},{app:"Slack",title:"#studio-design",text:"Three new comments on the landing page",id:2,index:2},{app:"Telegram",title:"Sam",text:"Are we still on for tonight?",id:4,index:3,opens:"Open",at:D(9,40)/1000},{app:"Telegram",title:"Sam",text:"I booked the table for eight",id:5,index:4,opens:"Open",at:D(9,38)/1000},{app:"Telegram",title:"گروه کتاب",text:"سلام، فایل را فرستادم",id:6,index:5,opens:"Open",at:D(9,12)/1000},{app:"Telegram",title:"Book club",text:"Lena: Chapter four was the best one so far, I read it twice and still found something new at the end of it",id:7,index:6,opens:"Open",at:D(8,55)/1000},{app:"Telegram",title:"Flat 12",text:"The lift is fixed",id:8,index:7,opens:"Open",at:D(8,30)/1000},{app:"Telegram",title:"Mum",text:"Call me",id:9,index:8,opens:"Open",at:D(8,2)/1000},{app:"\u200eWhatsApp",title:"Hiking group",text:"Alex: Sunday at seven?",id:10,index:9,opens:"Open",at:D(9,31)/1000},{app:"WhatsApp",title:"Hiking group",text:"Kim: I can drive",id:11,index:10,opens:"Open",at:D(9,30)/1000},{app:"Pill",title:"Meeting now",text:"Product design sync starts in 7 minutes",id:3,index:3}],
 later:[],routes:{},hints:[{id:"late",name:"Stop by midnight",why:"You kept going past midnight on 5 of 6 days, typically for 1 h 20 min"},{id:"breaks",name:"Take a break every 90 minutes",why:"You went 90 minutes or more without a 5-minute break on 5 of 6 days. The longest was 2 h 45 min"},{id:"busy",name:"No meetings 15:00 to 17:00",why:"These are your busiest hours, with an hour or more of work on 6 of 6 days"}],journal:{zones:["Europe/London","Asia/Tokyo","America/New_York"],habits:[],memos:[]}};
weather={city:"Lisbon",report:{timezone:"x",current:{temperature_2m:9,weather_code:1,apparent_temperature:7,relative_humidity_2m:41,wind_speed_10m:6,time:"2026-12-26T09:30"},daily:{time:[],sunrise:[],sunset:[]}}};
// The same sums as geometry in ui.lua, for a 37 px menu bar unless told otherwise.
function sampleBar(id,page,[w,h],labels=true,tall=37){
  const b=bars[id],camera=185,screen=innerWidth,form=b[page==="idle"?"closed":page==="home"?"open":"page"];
  const reach=!labels&&page!=="idle"&&b.short||form[0],high=form[1]===0?tall:form[1]<0?tall-form[1]:form[1];
  const wide=b.scale&&page==="idle"?reach*high/37:reach,dw=reach==="screen"?screen:reach==="panel"?w:Math.min(screen,camera+wide*(b.right?1:2));
  const small=page==="idle"||page==="home",width=small?dw:Math.max(b.right?2*(dw-camera/2):dw,w);
  return {width,height:small?high:high+(b.gap||0)+h,panel:{w,h},dock:{w:dw,h:high,camera,labels,gap:b.gap||0,x:b.right?innerWidth/2-camera/2:0}};
}
{
const Q=new URLSearchParams(location.search),T=Date.now(),pg=Q.get("page")||"home",bar=Q.get("bar")||(Q.get("look")==="classic"?"original":"capsules"),lay=bar==="original"?"dashboard":"capsules";
const SZ=SIZES;
const W=innerWidth,labels=Q.get("short")==null,camera=185,rest=pg==="idle";
const look=Q.get("look")||"editorial",s=pg==="home"&&look==="classic"?[760,248]:[...SZ[pg]];
if(SZ.worlds.includes(look)&&!["home","idle"].includes(pg))s[1]+=SZ.stage;
if(Q.get("shelf"))lookShelf=Q.get("shelf");
const habits=["Exercise","Read","Practice","Walk"].map((name,i)=>{const days={};for(let k=0;k<56;k++)if((k*7+i*13)%10<7-i)days[key(shift(new Date(),-k))]=1;return{name,days}});
trayState={sound:{level:46},wifi:{text:"Home 5G"},bluetooth:{on:true,canToggle:true,text:"Headphones"}};
utilityResult.Devices={brightness:.7,devices:[{kind:"Input",name:"Mic",active:true,mutable:true,muted:false}]};
netState.wifi={power:true,rows:[{name:"Home 5G",on:true,known:true,lock:true,bars:3},{name:"Office",known:true,lock:true,work:true,bars:3},{name:"The Long Neighbour Network Name 2.4 GHz",lock:true,bars:2},{name:"کافه",bars:1},{name:"Corporate",lock:true,work:true,bars:1}],failed:"The Long Neighbour Network Name 2.4 GHz",error:"Wrong password, or no answer"};
netState.bluetooth={power:true,can:true,error:Q.get("deny")?"permission":undefined,rows:[{name:"Headphones",id:"a",on:true,type:"Headphones",battery:"Left 80% · Right 75% · Case 40%"},{name:"Keyboard",id:"b",type:"Keyboard"}],near:[{name:"Speaker",id:"c"}]};
if(Q.get("net"))trayView=Q.get("net");if(Q.get("ask"))netAsk="The Long Neighbour Network Name 2.4 GHz";
if(Q.get("rec"))utilityResult.Capture={kind:"Capture",started:Date.now()/1000-72};
if(Q.get("tool")==="Voice")utilityResult.Voice={kind:"Voice",transcript:"Send the numbers to the team before the review"};
if(Q.get("tool")==="Capture"&&!Q.get("rec"))utilityResult.Capture={kind:"Capture",file:"/m/Pill 2026-12-26 at 09.40.00.mov"};
if(Q.get("tool"))pendingTool=Q.get("tool");
launchApps=["Calendar","Firefox","Finder","Mail","Maps","Music","Notes","Photos","Reminders","Safari","System Settings","Terminal","Visual Studio Code"].map(name=>({name,path:"/Applications/"+name+".app"}));
launchApps.forEach((a,i)=>launchIcons[a.path]=i%3===2?"":ICONS[i%4]);
launchQuery=Q.get("q")||"";
const st={...base,theme:Q.get("theme")||"own",look:Q.get("look")||"editorial",layout:lay,pinned:!!Q.get("pin"),page:pg,journal:{...base.journal,habits},
 openBar:bars[bar].open?bar:bar==="original"?bar:"capsules",closedBar:bar,bar,width:s[0]+(rest?24:68),height:s[1]};
if(lay==="capsules")Object.assign(st,sampleBar(bar,pg,s,labels,+Q.get("high")||37));
if(Q.get("battery"))st.battery={...base.battery,level:+Q.get("battery")};if(Q.get("alerts"))st.alerts=base.alerts.slice(0,+Q.get("alerts"));
st.suggest={on:!Q.get("off"),record:!Q.get("norecord"),next:SUGGEST[Q.get("suggest")],changes:(Q.get("made")||"").split(",").map(k=>SUGGEST[k]).filter(Boolean)};
update(st);if(pg==="clipboard")historyRows({saved:true,rows:[
 {id:"p",text:"git push --force-with-lease",app:"iTerm2",at:T/1000-9e4,count:14,pin:"b",long:27},
 {id:"1",text:"The new build is on staging. Can you take a look before lunch?\nI changed how recipes are sorted, so please try a few with long names.",app:"Discord",at:T/1000-60,count:1,long:134},
 {id:"2",text:"https://meet.example.com/abc-defg-hij",app:"Firefox",at:T/1000-300,count:2,long:37},{id:"3",text:"640 × 400",image:ICONS[0],size:"640 × 400",app:"Preview",at:T/1000-900,count:1},
 {id:"4",text:"#ff856a",app:"Code",at:T/1000-1000,count:1,long:7},{id:"5",text:"سلام، جلسه ساعت سه است",app:"Discord",at:T/1000-2000,count:1,long:40},
 {id:"6",text:"report.pdf\nbudget.xlsx",files:2,app:"Finder",at:T/1000-3000,count:1,long:22},...[..."abcdefg"].map((x,i)=>({id:x,text:"select count(*) from recipes where cook = '"+x+"' and added_at > now() - interval 1 day group by main_ingredient",app:"Terminal",at:T/1000-5000-i,count:1,long:100}))]});if(Q.get("find")){clipQuery=Q.get("find");render()}
if(pg==="done")report({period,rows:[{name:"recipe-app",workspace:"Work",count:214,branches:19,merges:16,added:9120,removed:4210,largest:[{title:"Sort recipes by season",repo:"recipe-app",lines:6240}]}]});
if(rest&&objects[bar]?.deep){ // Lua draws this layer, from the pictures the page sends.
  const show=()=>{const m=sent.findLast(m=>m.action==="hang")?.value;if(!m)return setTimeout(show,50);
    for(const src of [m.still,m.moving])if(src){const i=new Image();i.src=src;i.style.cssText="position:fixed;top:"+data.dock.h+"px;left:"+(innerWidth-m.w)/2+"px;width:"+m.w+"px;height:"+m.h+"px";document.body.append(i)}};show()}
if(Q.get("run"))eval(Q.get("run"));
if(Q.get("play"))setTimeout(()=>Scenes.play(look,+Q.get("play")),500);
if(lay==="capsules"){const n=document.createElement("div");n.style.cssText="position:fixed;z-index:5;top:0;left:50%;width:185px;height:"+Math.min(37,+Q.get("high")||37)+"px;transform:translateX(-50%);background:#000;border-radius:0 0 11px 11px";document.body.append(n)}

}
