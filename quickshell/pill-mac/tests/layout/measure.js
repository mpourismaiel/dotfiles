// Opens every page once and shows it in every Theme, then looks for controls
// that overflow or run into the camera.
const pages=["idle","home","launcher","launcher&q=calen","launcher&q=12*(3%2B4)","clock","tray","menu","appearance","inbox","windows","windows&app=4","windows&bar=original",
  "weather","agenda","emoji","done","finance","calendar","clipboard","tools&tool=Habits","tools&tool=Games","tools&tool=Clocks",
  "tray&net=wifi&ask=1","tray&net=bluetooth","tray&net=bluetooth&deny=1","tools&tool=Capture","tools&tool=Capture&rec=1","tools&tool=Voice","idle&rec=1","tools&tool=Devices","home&bar=original","idle&bar=original","home&short=1",
  ...["satellites","island","line","side","beads","fan"].flatMap(b=>["idle","home","tray"].map(p=>p+"&bar="+b)),...["sword","lightblade","racer","koobideh","slinger","ink","blackhole","blast","katana","nichirin"].flatMap(b=>["idle","home","tray","home&short=1"].map(p=>p+"&bar="+b)),"appearance&shelf=For you&suggest=tools&made=dock,view,look,bar","appearance&shelf=For you&off=1","appearance&shelf=For you&suggest=bar",
  "home&made=dock","tray&made=dock&bar=side","home&made=dock&bar=fan","home&made=dock&bar=satellites","tray&made=dock&bar=ink","menu&made=tools","home&bar=line&short=1","home&bar=side&short=1","home&bar=satellites&short=1"];
const fits=["tray","menu","launcher"];
(async()=>{
  let bad=0,count=0;
  for(const page of pages){
    const f=document.createElement("iframe");
    f.style="width:1000px;height:700px";f.src="pill.html?page="+page;document.body.append(f);
    await new Promise(r=>f.onload=r);
    const d=f.contentDocument,run=code=>f.contentWindow.eval(code);
    window.LOOKS=run("Object.keys(looks)");
    for(const look of window.LOOKS){
      run('{const s=[data.panel?.w??0,window.SZH??data.panel?.h??0],w=worldLooks.includes("'+look+'")&&!["home","idle"].includes(data.page)?stageHeight:0,c="'+look+'"==="classic"&&data.page==="home"&&data.layout==="dashboard";window.SZH=s[1];window.BASE??={w:data.width,h:data.height};update({...data,look:"'+look+'",theme:"own",panel:data.panel&&{w:s[0],h:s[1]+w},width:c?828:BASE.w,height:c?248:BASE.h+w})}');await d.fonts.ready;count++;
      const say=m=>{bad++;console.log("BAD "+look+" "+page+" "+m)};
      d.querySelectorAll("#dock .wing").forEach((w,i)=>{
        const q=w.getBoundingClientRect();
        if(w.scrollWidth>w.clientWidth+1||[...w.children].some(c=>{const r=c.getBoundingClientRect();return r.width&&(r.left<q.left-1||r.right>q.right+1)}))say("wing "+i+" "+w.scrollWidth+"/"+w.clientWidth);
      });
      const D=d.querySelector("#dock"),R=D.getBoundingClientRect(),cam=[500-92,500+92];
      if(!D.hidden)D.querySelectorAll("button").forEach(b=>{
        const r=b.getBoundingClientRect();if(!r.width)return;const name=b.title+" "+b.textContent.slice(0,14);
        if(r.left<R.left-1||r.right>R.right+1||r.bottom>R.bottom+1)say("outside the bar: "+name);
        if(r.top<30&&!b.className.includes("hang")&&r.right>cam[0]+1&&r.left<cam[1]-1&&r.width)say("behind the camera: "+name);
      });
      const s=d.querySelector("section");
      if(s&&s.scrollWidth>s.clientWidth+1)say("section is too wide "+s.scrollWidth+"/"+s.clientWidth);
      if(s&&fits.includes(page)&&s.scrollHeight>s.clientHeight+1)say("section is too tall "+s.scrollHeight+"/"+s.clientHeight);
      if(s&&page.startsWith("windows")){ // As high as what is on it, and no higher.
        const end=Math.max(...[...s.querySelectorAll("button")].map(b=>b.getBoundingClientRect().bottom)),spare=d.querySelector("main").getBoundingClientRect().bottom-(f.contentWindow.eval("data.look&&worldLooks.includes(look)?stageHeight:0"))-end;
        if(spare>60||s.scrollHeight>s.clientHeight+1)say("windows does not fit: "+Math.round(spare)+" px left, "+s.scrollHeight+"/"+s.clientHeight);
      }
      const home=d.querySelector("main.home");
      if(home&&page.includes("original")&&home.scrollHeight>home.clientHeight+1)say("dashboard is too tall "+home.scrollHeight+"/"+home.clientHeight);
      d.querySelectorAll("section button,section small,section h2").forEach(b=>{
        if(b.scrollWidth>b.clientWidth+2&&f.contentWindow.getComputedStyle(b).textOverflow!=="ellipsis"&&b.clientWidth)
          say("cut off: "+b.className+" "+b.textContent.slice(0,24)+" "+b.scrollWidth+"/"+b.clientWidth);
      });
    }
    f.remove();
  }
  // The deck, open with four and six desktops, and closed for every bar.
  const looksList=window.LOOKS;
  for(const q of ["deck=deck","deck=deck&desks=6&shown=5","deck=private",...["original","capsules","satellites","island","line","side","beads","fan"].map(b=>"deck=tab&bar="+b)]){
    const f=document.createElement("iframe"),tab=q.includes("=tab");
    f.style="width:"+(tab?126:q.includes("6")?926:700)+"px;height:"+(tab?20:336)+"px";f.src="deck.html?"+q;document.body.append(f);
    await new Promise(r=>f.onload=r);const d=f.contentDocument,main=d.querySelector("main");
    for(const look of looksList){
      d.documentElement.dataset.theme=look;await d.fonts.ready;count++;
      const say=m=>{bad++;console.log("BAD "+look+" "+q+" "+m)},box=main.getBoundingClientRect();
      if(!main.querySelector(tab?".handle i":".desk"))say("empty");
      if(main.scrollHeight>main.clientHeight+1||main.scrollWidth>main.clientWidth+1)say("too big "+main.scrollWidth+"x"+main.scrollHeight);
      d.querySelectorAll(".desk,.handle,h3 button,.columns section").forEach(b=>{const r=b.getBoundingClientRect();if(r.left<box.left-1||r.right>box.right+1||r.bottom>box.bottom+1)say("outside: "+b.className+" "+b.textContent.slice(0,20))});
      d.querySelectorAll(".desk .apps").forEach(b=>{const r=b.getBoundingClientRect(),p=b.parentElement.getBoundingClientRect();if(r.bottom>p.bottom+1||b.scrollWidth>b.clientWidth+1)say("card is cut")});
    }
    f.remove();
  }
  // What is selected must be readable, in every Theme and in the Living sky by day.
  for(const page of ["tray&net=wifi&ask=1","tray&net=bluetooth&deny=1","tools&tool=Capture","tools&tool=Voice","tools&tool=Devices","tools&tool=Habits","inbox","tray","appearance","appearance&shelf=For you&suggest=tools&made=dock","done","finance","agenda","calendar","clipboard","emoji","windows"]){
    const f=document.createElement("iframe");
    f.style="width:1000px;height:700px";f.src="pill.html?page="+page;document.body.append(f);
    await new Promise(r=>f.onload=r);const d=f.contentDocument,run=code=>f.contentWindow.eval(code);
    d.head.insertAdjacentHTML("beforeend","<style>*,:root{transition:none!important;animation:none!important}</style>");
    const pen=document.createElement("canvas").getContext("2d",{willReadFrequently:true});
    const rgba=c=>{pen.clearRect(0,0,1,1);pen.fillStyle=c;pen.fillRect(0,0,1,1);return [...pen.getImageData(0,0,1,1).data]};
    const light=c=>{const [r,g,b]=c.map(x=>(x/=255)<=.03928?x/12.92:((x+.055)/1.055)**2.4);return .2126*r+.7152*g+.0722*b};
    for(const [look,theme] of [...looksList.map(l=>[l,"own"]),...run("skyLooks").map(l=>[l,"sky"])]){
      run('update({...data,look:"'+look+'",theme:"'+theme+'"})');count++;
      d.querySelectorAll("section button.active,section button.on").forEach(b=>{
        const s=f.contentWindow.getComputedStyle(b),back=rgba(s.backgroundColor);
        if(!b.textContent.trim()||back[3]<250||s.backgroundImage!=="none")return;
        const [x,y]=[light(back),light(rgba(s.color))].sort((p,q)=>q-p),ratio=(x+.05)/(y+.05);
        if(ratio<2.5){bad++;console.log("BAD "+look+" "+theme+" "+page+" cannot read the selected "+b.textContent.slice(0,14)+" "+ratio.toFixed(1))}
      });
    }
    f.remove();
  }
  // Ticking a task redraws the page. It must stay where it was, with its lists open.
  for(const [page,box] of [["agenda","section"],["calendar","aside"],["clock","section"]]){
    const f=document.createElement("iframe");
    f.style="width:1000px;height:700px";f.src="pill.html?page="+page;document.body.append(f);
    await new Promise(r=>f.onload=r);const run=code=>f.contentWindow.eval(code);count++;
    const say=m=>{bad++;console.log("BAD "+page+" "+m)};
    run('update({...data,entries:Array.from({length:40},(_,i)=>({kind:"task",date:key(new Date()),title:"Task "+i,done:i>30}))})');
    run('root.querySelectorAll("details").forEach(d=>d.open=true);root.querySelector("'+box+'").scrollTo({top:300,behavior:"instant"})');
    const at=()=>Math.round(run('root.querySelector("'+box+'").scrollTop')),lists=()=>run('root.querySelectorAll("details[open]").length'),from=at(),open=lists();
    if(from<200)say("sample does not scroll "+from);
    // The Pill answers a tick with the saved entries, and Emacs with its tasks.
    run('root.querySelector("[data-action=tick][data-value=\\"12\\"]").click();update({...data,entries})');
    if(Math.abs(at()-from)>2||lists()<open)say("jumped after a tick: "+from+" to "+at()+", open lists "+open+" to "+lists());
    run('orgUpdate({rows:orgTasks})');
    if(Math.abs(at()-from)>2)say("jumped after an Org tick: "+from+" to "+at());
    f.remove();
  }
  // The habit card says when it is drawn, outlives other alerts and its own time, and tells when it is closed.
  for(const look of looksList)for(const q of ["habit","habits"]){
    const f=document.createElement("iframe");
    f.style="width:400px;height:400px";f.src="alerts.html?alerts="+q+"&look="+look;document.body.append(f);
    await new Promise(r=>f.onload=r);await f.contentDocument.fonts.ready;count++;
    const w=f.contentWindow,d=f.contentDocument,card=d.querySelector(".keep"),say=m=>{bad++;console.log("BAD "+look+" card "+q+" "+m)};
    const sent=a=>(w.sent||[]).filter(m=>m.action===a&&m.value==="habits").length;
    d.querySelectorAll(".keep :is(strong,p)").forEach(b=>{if(b.scrollWidth>b.clientWidth+1||b.scrollHeight>b.clientHeight+1)say("cut off: "+b.textContent)});
    if(sent("shown")!==1)say("did not say it was shown");
    if(look===looksList[0]){
      for(let i=0;i<4;i++)w.eval('addAlert({id:"t'+i+'",title:"Test '+i+'",text:"x"})');
      card.onmouseleave?.();
      await new Promise(r=>setTimeout(r,500));
      if(d.querySelectorAll(".alert").length!==3)say("not three cards: "+d.querySelectorAll(".alert").length);
      await new Promise(r=>setTimeout(r,20000));
      if(!card.isConnected||d.querySelectorAll(".alert").length!==1)say("the card must stay and the others leave");
    }
    if(q==="habit"){card.querySelector(".shut").click();if(sent("shut")!==1||sent("open"))say("closing it must not open it")}
    else{card.click();if(sent("open")!==1||sent("shut"))say("a click must open it")}
    f.remove();
  }
  // A suggestion: both answers show, nothing is cut, it stays, and each click says one thing.
  for(const look of looksList)for(const [i,q] of ["tools","dock","view","done","look","bar","inbox"].entries()){
    const f=document.createElement("iframe");
    f.style="width:400px;height:400px";f.src="alerts.html?alerts=1&suggest="+q+"&look="+look;document.body.append(f);
    await new Promise(r=>f.onload=r);await f.contentDocument.fonts.ready;count++;
    const w=f.contentWindow,d=f.contentDocument,say=m=>{bad++;console.log("BAD "+look+" suggestion "+q+" "+m)};
    for(let n=0;n<100&&!d.querySelector(".asks");n++)await new Promise(r=>setTimeout(r,50));
    const card=d.querySelector(".asks");if(!card){say("no card");f.remove();continue}
    const box=card.getBoundingClientRect(),sent=()=>(w.sent||[]).filter(m=>m.value==="suggest").map(m=>m.action).join();
    card.querySelectorAll(".mock,.mockSide,.mockBar,button").forEach(b=>{const r=b.getBoundingClientRect();if(r.left<box.left-1||r.right>box.right+1||r.bottom>box.bottom+1)say("outside: "+b.className)});
    card.querySelectorAll(":is(strong,p,.mockName,.mockBar,.mockChips,.mockMonth,.mockShape)").forEach(b=>{if(b.scrollWidth>b.clientWidth+1)say("cut off: "+b.className+b.textContent)});
    if([...card.querySelectorAll("button")].map(b=>b.textContent).join()!=="No,Try it"||card.querySelector(".shut"))say("its answers");
    if(sent()!=="shown")say("said "+sent());
    [card.querySelector(".no"),card.querySelector(".go"),card][i%3].click();
    if(sent()!=="shown,"+["no","act","open"][i%3])say("a click said "+sent());
    f.remove();
  }
  // Accepting one while the page is open moves the keys at once, and they still work.
  {
    const f=document.createElement("iframe");f.style="width:1000px;height:700px";f.src="pill.html?page=menu";document.body.append(f);
    await new Promise(r=>f.onload=r);const run=code=>f.contentWindow.eval(code);count++;
    const first=()=>run('[root.querySelector(".menuGrid button").textContent,dock.querySelectorAll("[data-action=dock]")[3].dataset.value].join()');
    const say=m=>{bad++;console.log("BAD accepted: "+m)};
    if(first()!=="Calendar,inbox")say("before "+first());
    run('update({...data,suggest:{on:true,record:true,next:null,changes:[SUGGEST.tools,SUGGEST.dock]}})');
    if(first()!=="Clipboard,tray")say("after "+first());
    run('update({...data,suggest:{on:true,record:true,next:null,changes:[]}})');
    if(first()!=="Calendar,inbox")say("undone "+first());
    f.remove();
  }
  console.log("DONE "+count+" bad "+bad);
})();
