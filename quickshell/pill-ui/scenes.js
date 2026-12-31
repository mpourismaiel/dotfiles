// Small living pictures for the themes. Two canvases sit inside the open page
// and are as large as it, so nothing can be drawn outside it. They move for a
// few seconds after a page opens or when the pointer reaches them, then rest.
// Scenes.add(id,{back,front,egg}):
//   back(g,w,h,S)      behind the page
//   front(g,w,h,S,box) over the page, only for eyes that follow the pointer
//   notch(g,w,h,S,box) a small area around the notch while the Pill is open. box
//                      is null when no page is open below. wide:true makes the
//                      area as wide as the page
//   egg {word,ms,start(),draw(g,w,h,p,S,box)}, p runs from 0 to 1
const Scenes=(()=>{
  const all={}, TAU=Math.PI*2;
  const canvas=id=>{const c=document.createElement("canvas");c.id=id;c.setAttribute("aria-hidden","true");return c};
  const behind=canvas("sceneBack"), front=canvas("sceneFront"), notch=canvas("sceneNotch");
  document.body.append(notch);
  // Pages replace their HTML, so put the same canvas back each time.
  new MutationObserver(()=>{if(data.page!=="idle"&&root.firstChild!==behind)root.prepend(behind,front)}).observe(root,{childList:true});
  const rnd=i=>{const x=Math.sin(i*127.1+311.7)*43758.5453;return x-Math.floor(x)};
  const clamp=(v,a=0,b=1)=>Math.max(a,Math.min(b,v)), mix=(a,b,t)=>a+(b-a)*t;
  const ease=t=>1-(1-clamp(t))**3, bounce=t=>{t=clamp(t);return 1+2.7*(t-1)**3+1.7*(t-1)**2};
  const dot=(g,x,y,r,fill)=>{g.beginPath();g.arc(x,y,Math.max(0,r),0,TAU);if(fill)g.fillStyle=fill;g.fill()};
  const oval=(g,x,y,rx,ry,fill,turn=0)=>{g.beginPath();g.ellipse(x,y,Math.max(0,rx),Math.max(0,ry),turn,0,TAU);if(fill)g.fillStyle=fill;g.fill()};
  const poly=(g,pts,fill)=>{g.beginPath();pts.forEach(([x,y],i)=>i?g.lineTo(x,y):g.moveTo(x,y));g.closePath();if(fill)g.fillStyle=fill;g.fill()};
  const line=(g,pts,stroke,width=1)=>{g.beginPath();pts.forEach(([x,y],i)=>i?g.lineTo(x,y):g.moveTo(x,y));g.strokeStyle=stroke;g.lineWidth=width;g.stroke()};
  const at=(g,x,y,turn,scale,fn)=>{g.save();g.translate(x,y);if(turn)g.rotate(turn);if(scale!==1)Array.isArray(scale)?g.scale(...scale):g.scale(scale,scale);fn();g.restore()};
  const fade=(g,x0,y0,x1,y1,...stops)=>{const f=g.createLinearGradient(x0,y0,x1,y1);stops.forEach((c,i)=>f.addColorStop(i/(stops.length-1),c));return f};
  const glow=(g,x,y,r,inner,outer="transparent")=>{const f=g.createRadialGradient(x,y,0,x,y,Math.max(.1,r));f.addColorStop(0,inner);f.addColorStop(1,outer);g.fillStyle=f;g.fillRect(x-r,y-r,2*r,2*r)};
  const words=(g,text,x,y,font,fill,align="center")=>{g.font=font;g.textAlign=align;g.textBaseline="middle";g.fillStyle=fill;g.fillText(text,x,y)};
  const hills=(g,w,base,height,seed,fill,floor)=>{
    g.beginPath();g.moveTo(-9,floor);
    for(let x=-9;x<=w+9;x+=9)g.lineTo(x,base-height*(.5+.32*Math.sin(x*.011+seed)+.18*Math.sin(x*.029+seed*2.3)));
    g.lineTo(w+9,floor);g.closePath();g.fillStyle=fill;g.fill();
  };

  let opened=0,lastMove=0,px=-999,py=-999,until=0,notchUntil=0,barUntil=0,running=false,drawn=0,time=4,notchTime=4,egg=null,lastAlerts=0,shown="",colours={};
  const still=()=>reduced.matches;
  // Registered colours read back as rgb(). Scenes add their own alpha to #rrggbb.
  const hex=c=>/^rgb/.test(c)?"#"+c.match(/[\d.]+/g).slice(0,3).map(n=>Math.round(+n).toString(16).padStart(2,"0")).join(""):c;
  function readColours(el){
    const s=getComputedStyle(el),c={};
    for(const n of ["bg","glow","red","gold","ink","dim","tile"])c[n]=hex(s.getPropertyValue("--"+n).trim());
    return c;
  }
  const visible=()=>data.page!=="idle"&&!(data.layout==="capsules"&&data.page==="home");
  const staged=()=>document.documentElement.classList.contains("staged");
  function state(){
    const d=new Date(),hour=d.getHours()+d.getMinutes()/60;
    const level=typeof data.battery==="object"?data.battery?.level:data.battery;
    return {t:time,age:still()?99:time-opened,idle:time-lastMove,px:px-root.offsetLeft,py:py-root.offsetTop,speed:.3,hour,night:hour<6.5||hour>=18,
      battery:clamp((level??80)/100),charging:!!data.battery?.charging,alerts:data.private?0:alerts.length,volume:clamp((data.volume??40)/100),
      soon:data.private?undefined:nextMeeting(),tasks:data.private?0:entries.filter(e=>e.kind==="task").concat(orgTasks).filter(e=>!e.done).length,
      focus:!!data.focus?.kind,weather:weather.report?.current?.weather_code??0,day:Math.floor(+d/864e5),c:colours,
      stage:staged()?stageHeight:0,page:data.page,camera:{w:185,h:0}};
  }
  function fit(c,w,h){
    const k=devicePixelRatio||1,W=Math.round(w*k),H=Math.round(h*k);
    if(c.width!==W||c.height!==H){c.width=W;c.height=H;c.style.width=w+"px";c.style.height=h+"px"}
    const g=c.getContext("2d");g.setTransform(k,0,0,k,0,0);g.clearRect(0,0,w,h);return g;
  }
  // The notch area: 90 px on each side and 56 px below it. Fan puts keys there.
  function drawNotch(){
    const s=all[look],on=s?.notch&&data.page!=="idle"&&data.bar!=="fan";
    if(!on){if(notch.width>1)fit(notch,1,1);return}
    const camera={w:data.layout==="capsules"?data.dock.camera:185,h:data.layout==="capsules"?Math.min(39,data.dock.h):37};
    const page=visible()?{w:root.offsetWidth,h:root.offsetHeight}:null,wide=s.wide&&page;
    const w=wide?page.w:camera.w+180,h=camera.h+(wide?page.h*.45:56),g=fit(notch,w,h),S=state();
    // One side can keep its notch away from the middle of the window.
    const middle=data.bar==="side"?data.dock.x+camera.w/2:innerWidth/2,left=middle-w/2;
    notch.style.left=left+"px";
    g.save();s.notch(g,w,h,{...S,t:notchTime,camera,px:px-left,py},page);g.restore();
  }
  function draw(){
    if(!visible()){if(front.width>1){fit(front,1,1);fit(behind,1,1)}return}
    const s=all[look],S=state(),w=root.offsetWidth,h=root.offsetHeight,box={x:0,y:0,w,h};
    const b=fit(behind,w,h),g=fit(front,w,h);
    if(s?.back){b.save();s.back(b,w,h,S);b.restore()}
    if(s?.front){g.save();s.front(g,w,h,S,box);g.restore()}
    if(egg){
      const p=(performance.now()-egg.from)/egg.ms;
      if(egg.still!=null||p<1){
        const k=Math.min(1,w/560); // Small pages get a smaller show, so it still fits.
        g.save();g.scale(k,k);all[egg.id].egg.draw(g,w/k,h/k,egg.still??p,S,{x:0,y:0,w:w/k,h:h/k});g.restore();
      }
      else{egg=null;draw()}
    }
  }
  // Time only passes while the scenery is moving, so it never jumps.
  function tick(now){
    if(now-drawn>=32){const step=Math.min(.05,(now-drawn)/1000);drawn=now;
      if(now<until||egg){time+=step*(egg?1:.7);draw()}
      notchTime+=step;drawNotch();
      if(objects[data.bar]&&(now<barUntil||now<until)){forgeTime+=step;paintDock()}
    }
    if(now<until||now<notchUntil||now<barUntil||egg)requestAnimationFrame(tick);else running=false;
  }
  // Move for a moment, then leave the last picture up.
  function wake(ms=4000){
    const open=all[look]?.notch&&data.page!=="idle";
    if(!all[look]||!(visible()||open)||still()||document.hidden){draw();drawNotch();return}
    if(visible())until=Math.max(until,performance.now()+ms);
    if(open)notchUntil=performance.now()+25000;
    if(!running){running=true;requestAnimationFrame(tick)}
  }
  // The material of an object bar moves for a moment: water, light, drops, sparks.
  function stir(ms=1400){
    if(!objects[data.bar]||still()||document.hidden)return;
    barUntil=Math.max(barUntil,performance.now()+ms);
    if(!running){running=true;requestAnimationFrame(tick)}
  }
  // At rest it stirs by itself only on power. On battery it waits for you or an alert.
  setInterval(()=>data.battery?.source==="AC Power"&&stir(1600),9000);
  function changed(){
    colours=readColours(document.documentElement);
    const mark=data.page+look+data.layout;
    if(mark!==shown){
      shown=mark;opened=time;egg=null;until=notchUntil=0;
      wake();
      if(data.greet&&visible())play();
    }else if(alerts.length>lastAlerts)wake(2500);
    else{draw();drawNotch()}
    lastAlerts=alerts.length;
  }
  // The scenery answers the pointer only where you can see it.
  function pointer(x,y){
    if(x===px&&y===py)return;
    px=x;py=y;lastMove=time;
    if(all[look]?.notch&&data.page!=="idle"&&(performance.now()>notchUntil||y<130))wake(1);
    if(!visible())return;
    if(all[look]?.front)wake(500);
    else if(staged()&&y>root.offsetTop+root.offsetHeight-stageHeight)wake(2500);
  }
  // A short show inside the page. It plays from its button or secret word, and
  // once by itself on the first page opened after the Mac starts.
  function play(id=look,stillAt=null){
    const e=all[id]?.egg;
    if(!e||!visible()||(stillAt===null&&(egg||still())))return false;
    egg={id,ms:Math.min(e.ms,3200),from:performance.now(),still:stillAt};
    e.start?.();
    if(stillAt===null)wake(egg.ms+100);else draw();
    return true;
  }
  // Small pictures of each theme for the Appearance page.
  function thumb(c,id,host){
    c.style.width=c.style.height="";
    const w=c.clientWidth,h=c.clientHeight,s=all[id];
    if(!w||!s?.back)return;
    const g=fit(c,w,h),k=.52;c.style.width=c.style.height="";
    g.scale(k,k);
    s.back(g,w/k,h/k,{t:7,age:99,idle:0,px:w,py:0,speed:.4,hour:id==="popup"?10:21,night:id!=="popup",battery:.62,alerts:3,volume:.5,soon:5,tasks:3,weather:71,
      day:20815,c:readColours(host),stage:h/k*.72,page:"thumb",camera:{w:0,h:0}});
  }
  document.addEventListener("pointermove",e=>pointer(e.clientX,e.clientY));
  return {all,add:(id,s)=>{all[id]=s},changed,pointer,play,thumb,wake,stir,draw,TAU,rnd,clamp,mix,ease,bounce,dot,oval,poly,line,at,fade,glow,words,hills};
})();

// The everyday and machine themes. Each keeps its own quiet movement.
{
const {add,TAU,rnd,clamp,mix,ease,bounce,dot,oval,poly,line,at,fade,glow,words,hills}=Scenes;

add("editorial",{
  back(g,w,h,S){ // Dust in lamplight.
    glow(g,w*.62,h*1.04,h*.9*(1+.02*Math.sin(S.t*7)+.015*Math.sin(S.t*11.3)),S.c.glow+"66");
    for(let i=0;i<34;i++){
      const x=(rnd(i)*w+S.t*(3+5*rnd(i+50)))%w, y=(rnd(i+9)*h-S.t*(2+4*rnd(i+70))%h+h)%h;
      g.globalAlpha=.12+.22*Math.abs(Math.sin(S.t*.6+i));dot(g,x,y,.6+rnd(i+30),S.c.gold);
    }
  },
  egg:{word:"extra",ms:5200,draw(g,W,H,p,S,box){ // The old film newspaper.
    const s=p<.3?ease(p/.3):p>.88?1-ease((p-.88)/.12):1, w=Math.min(430,W*.7), h=Math.min(H*.86,340);
    at(g,W/2,(box?box.y+box.h/2:H/2),p<.3?(1-ease(p/.3))*-TAU*2.5:-.05,s,()=>{
      g.shadowColor="#0009";g.shadowBlur=30;g.fillStyle="#efe6d2";g.fillRect(-w/2,-h/2,w,h);g.shadowBlur=0;
      const ink="#211a13";g.fillStyle=ink;
      words(g,"The Daily Pill",0,-h/2+32,"34px DM",ink);g.fillRect(-w/2+16,-h/2+56,w-32,1.5);g.fillRect(-w/2+16,-h/2+60,w-32,.6);
      words(g,"LATE EDITION  ·  "+new Date().toLocaleDateString("en-GB",{weekday:"long",day:"numeric",month:"long"}).toUpperCase(),0,-h/2+71,"9px Mono",ink);
      const n=S.tasks;
      words(g,n?"LOCAL PERSON HAS":"LOCAL PERSON HAS",0,-h/2+103,"27px DM",ink);
      words(g,n?n+(n===1?" TASK":" TASKS")+", STAYS CALM":"NOTHING TO DO",0,-h/2+135,"27px DM",ink);
      const top=-h/2+162;
      g.strokeStyle=ink;g.strokeRect(-w/2+18,top,w*.42,h/2-top-20);
      dot(g,-w/2+18+w*.21,top+44,17,ink);poly(g,[[-w/2+18+w*.1,h/2-21],[-w/2+18+w*.21,top+58],[-w/2+18+w*.32,h/2-21]],ink);
      for(let c=0;c<2;c++)for(let y=top+4;y<h/2-22;y+=8){g.globalAlpha=.55;g.fillRect(-w/2+w*.42+34+c*w*.25,y,w*.22*(y+8>h/2-24?.5:.94+.06*rnd(y+c)),2.2)}
    });
  }}
});

const balloon=(g,x,y,s,a,b)=>at(g,x,y,0,s,()=>{
  const skin=w=>{g.beginPath();g.moveTo(-6*w,32);g.bezierCurveTo(-12*w,18,-27*w,6,-27*w,-10);g.bezierCurveTo(-27*w,-44,27*w,-44,27*w,-10);g.bezierCurveTo(27*w,6,12*w,18,6*w,32);g.closePath()};
  [1,.72,.42,.14].forEach((w,i)=>{skin(w);g.fillStyle=i%2?b:a;g.fill()});
  line(g,[[-7,30],[-4,44]],"#0008");line(g,[[7,30],[4,44]],"#0008");g.fillStyle="#7a4f2c";g.fillRect(-5,44,10,8);
});
add("classic",{
  back(g,w,h,S){ // The hour's sky over a ridge, with a few birds.
    if(document.documentElement.classList.contains("living")&&S.page!=="thumb")return;
    const p=clamp((S.hour-6)/12), sun=S.night?((S.hour+6)%24)/12:p, base=S.page==="home"?h:h, k=Math.min(h,190);
    const x=w*(.12+.76*sun), y=base-k*(.32+.5*Math.sin(Math.PI*sun));
    glow(g,x,y,k*1.1,S.c.gold+"30");g.globalAlpha=S.night?.5:.75;
    // Pages already draw the sun on their weather card.
    if(S.page!=="thumb"){}
    else if(S.night){g.beginPath();g.arc(x,y,k*.11,.6,.6+Math.PI*1.25);g.arc(x+k*.045,y-k*.045,k*.095,Math.PI*1.75,.75,true);g.fillStyle=S.c.gold;g.fill()}
    else dot(g,x,y,k*.12,S.c.gold);
    if(S.night)for(let i=0;i<26;i++){g.globalAlpha=.15+.4*Math.abs(Math.sin(S.t*.8+i*2));dot(g,rnd(i)*w,rnd(i+7)*h*.7,.8,S.c.ink)}
    g.globalAlpha=.5;hills(g,w,base-6,k*.36,1.2,S.c.glow,base);g.globalAlpha=.8;hills(g,w,base+4,k*.24,4.1,S.c.bg,base);
    g.globalAlpha=.5;
    if(!S.night&&S.page!=="home")for(let i=0;i<4;i++){const bx=(S.t*14+i*23)%(w+80)-40,by=base-k*.75+i%2*8+Math.sin(S.t+i)*4,f=3*Math.sin(S.t*7+i);line(g,[[bx-6,by-f],[bx,by],[bx+6,by-f]],S.c.ink,1.3)}
  },
  egg:{word:"balloon",ms:9000,draw(g,W,H,p,S){
    const set=["#ff856a","#edc885","#94bcff","#bbdc94","#c2a5ff","#ff91ae"];
    for(let i=0;i<9;i++){const s=.6+rnd(i)*.9,y=H+80-(p*1.35-rnd(i+20)*.28)*(H+190);balloon(g,W*(.06+.11*i)+Math.sin(p*9+i)*14,y,s,set[i%6],"#fff4dc")}
  }}
});

add("orbit",{
  back(g,w,h,S){ // A small solar system hung from the notch.
    g.strokeStyle=S.c.gold;
    for(let i=0;i<5;i++){
      const r=90+i*w*.13;g.globalAlpha=.09;g.lineWidth=1;g.beginPath();g.ellipse(w/2,0,r,r*.62,0,0,Math.PI);g.stroke();
      const a=(S.t*(.13/(i+1)+.02)+i*1.7)%Math.PI,x=w/2+Math.cos(a)*r,y=Math.sin(a)*r*.62;
      g.globalAlpha=.4;dot(g,x,y,2.5+i*.8,i%2?S.c.ink:S.c.gold);
      if(i===2){g.globalAlpha=.25;g.beginPath();g.ellipse(x,y,9,3,.4,0,TAU);g.stroke()}
      if(i<S.alerts){g.globalAlpha=.6;dot(g,x+Math.cos(S.t*2+i)*9,y+Math.sin(S.t*2+i)*9,1.4,S.c.ink)}
    }
  },
  egg:{word:"slingshot",ms:5200,
    draw(g,W,H,p,S,box){ // A comet swings around the notch and leaves.
      const pos=q=>{if(q<.4){const k=q/.4;return [mix(-60,W/2-130,k),mix(H+60,60,k**.8)]}if(q<.62){const a=Math.PI+(q-.4)/.22*-Math.PI;return [W/2+Math.cos(a)*130,60+Math.sin(a)*Math.min(110,H*.4)]}const k=(q-.62)/.38;return [mix(W/2+130,W+80,k),mix(60,H+80,k**1.4)]};
      for(let i=60;i>=0;i--){const q=p-i*.0035;if(q<0)continue;const [x,y]=pos(q);g.globalAlpha=(1-i/60)**2*.8;dot(g,x+(rnd(i)-.5)*i*.12,y+(rnd(i+5)-.5)*i*.12,6*(1-i/75),i<4?"#fff":S.c.gold)}
  }}
});

add("cyberpunk",{
  back(g,w,h,S){ // A night skyline with a few lights going on and off.
    for(let i=0;i<26;i++){
      const bw=w/22,x=i*bw-8,bh=26+rnd(i+S.day%7)*Math.min(110,h*.3);g.globalAlpha=.75;g.fillStyle="#111c30";g.fillRect(x,h-bh,bw-3,bh);
      for(let k=0;k<bh/9-1;k++)for(let c=0;c<3;c++)if(rnd(i*31+k*7+c)>.7){g.globalAlpha=.34+.3*(rnd(i+k+Math.floor(S.t*1.3+rnd(k)*9))>.93);g.fillStyle=rnd(i+c*3)>.5?S.c.gold:"#ff2e63";g.fillRect(x+4+c*(bw-10)/3,h-bh+5+k*9,3,3)}
    }
  },
  egg:{word:"breach",ms:5600,
    draw(g,W,H,p,S,box){
      const w=Math.min(470,W*.8),h=Math.min(300,H*.8),x=W/2-w/2,y=(box?box.y:0)+((box?box.h:H)-h)/2;
      g.globalAlpha=Math.min(1,p*12,(1-p)*12);g.fillStyle="#07070dee";g.fillRect(x,y,w,h);g.strokeStyle="#f8ef00";g.lineWidth=2;g.strokeRect(x,y,w,h);
      g.fillStyle="#f8ef00";g.fillRect(x,y,w,26);words(g,"BREACH PROTOCOL",x+12,y+14,"700 14px Chakra","#0a0a12","left");
      if(p<.7){
        const hex=["1C","55","BD","E9","7A","FF"],step=Math.floor(p/.7*7);
        for(let r=0;r<6;r++)for(let c=0;c<6;c++){const hit=(c===step&&r===(step*2+1)%6)||(c<step&&r===(c*2+1)%6);const cx=x+40+c*38,cy=y+60+r*34;
          if(c===step){g.fillStyle="#f8ef0018";g.fillRect(cx-18,y+40,36,6*34)}
          words(g,hit&&c<step?"[ ]":hex[Math.floor(rnd(r*7+c+S.day)*6)],cx,cy,"17px ShareTech",hit?"#37e2ff":"#c9d44a")}
        words(g,"BUFFER",x+290,y+54,"12px ShareTech","#86a5b5","left");
        for(let i=0;i<4;i++){g.strokeStyle=i<step?"#37e2ff":"#34506a";g.strokeRect(x+290+i*34,y+68,28,26);if(i<step)words(g,hex[i],x+304+i*34,y+82,"14px ShareTech","#37e2ff")}
        g.fillStyle="#ff2e63";g.fillRect(x+290,y+116,(w-310)*(1-p/.7),5);
      }else{words(g,"ACCESS GRANTED",W/2,y+h/2-8,"700 36px Chakra","#f8ef00");words(g,"You now have full control of your own calendar.",W/2,y+h/2+28,"15px ShareTech","#37e2ff")}
  }}
});

const cards=[];
const eyes=(g,x,y,S)=>{
  for(const side of [-1,1]){
    const X=x+side*11,a=Math.atan2(S.py-y,S.px-X),d=Math.min(4,Math.hypot(S.px-X,S.py-y)/20),shut=S.t%6<.15;
    oval(g,X,y,10,shut?1:10,"#000");if(!shut){oval(g,X,y,8.5,8.5,"#fff");dot(g,X+Math.cos(a)*d,y+Math.sin(a)*d,3,"#000")}
  }
};
add("system84",{
  back(g,w,h,S){ // Pages stay plain. Only the small picture in Appearance needs a scene.
    if(S.page!=="thumb")return;
    for(let y=h*.62;y<h;y+=4)line(g,[[0,y],[w,y]],"#000",1.3);
    g.fillStyle="#fff";g.fillRect(w*.6,h*.6,60,h);eyes(g,w*.6+30,h*.8,S);
  },
  front(g,W,H,S,box){ // Two eyes in the title bar watch the pointer.
    if(!box||box.w<300)return;
    eyes(g,box.x+box.w/2,box.y+21,S);
  },
  egg:{word:"bomb",ms:8200,start(){cards.length=0},draw(g,W,H,p,S,box){ // Winning cards and a polite error.
    const suits="♠♥♣♦";
    for(let i=0;i<9;i++){
      const from=i*.05;if(p<from)continue;
      const T=(p-from)*8.2,dir=i%2?1:-1,vx=dir*(70+rnd(i)*110),x0=W/2+dir*(60+30*rnd(i+4));
      for(let k=0;k<Math.min(60,T/.06);k++){
        const t=k*.06,x=x0+vx*t;let y=30+320*t*t,v=640*t;const floor=Math.max(60,H-62);
        if(y>floor){const n=Math.floor(Math.log(Math.max(1,1+(t-.9)))*3)+1;y=floor-Math.abs(Math.sin((t-Math.sqrt((floor-30)/320))*4.2))*floor*.7*Math.exp(-n*.35)}
        if(x<-50||x>W+50)break;
        g.fillStyle="#fff";g.fillRect(x,y,40,56);g.strokeStyle="#000";g.lineWidth=1;g.strokeRect(x+.5,y+.5,40,56);
        words(g,"KQJA"[i%4]+suits[i%4],x+12,y+12,"12px Chicago","#000");words(g,suits[i%4],x+21,y+36,"22px Chicago","#000");
      }
    }
    if(p>.12&&p<.97){
      const w=350,h=118,x=W/2-w/2,y=(box?box.y+70:0)+4;
      g.fillStyle="#fff";g.fillRect(x,y,w,h);g.strokeStyle="#000";g.lineWidth=1.5;g.strokeRect(x,y,w,h);g.lineWidth=3;g.strokeRect(x+5,y+5,w-10,h-10);
      dot(g,x+42,y+50,16,"#000");line(g,[[x+50,y+36],[x+57,y+27],[x+64,y+31]],"#000",2.5);if(Math.floor(S.t*6)%2)words(g,"✦",x+67,y+31,"13px Chicago","#000");
      words(g,"Sorry, a system error",x+80,y+36,"14px Chicago","#000","left");words(g,"has not occurred.",x+80,y+55,"14px Chicago","#000","left");
      g.lineWidth=1.5;g.beginPath();g.roundRect(x+w-98,y+h-40,80,23,8);g.stroke();words(g,"Nice",x+w-58,y+h-28,"13px Chicago","#000");
    }
  }}
});

add("phosphor",{
  back(g,w,h,S){ // Noise crawls along the foot of the tube.
    g.globalAlpha=.26;g.font="13px VT";g.textAlign="left";g.fillStyle="#41ff7f";
    for(let i=0;i<w/8;i++){const c=rnd(i+Math.floor(S.t*(1+rnd(i)*5)));g.fillText(c>.55?"01·:/#"[Math.floor(c*77)%6]:" ",i*8,h-4)}
  },
  egg:{word:"wake up",ms:7400,draw(g,W,H,p,S){
    g.globalAlpha=Math.min(1,p*8,(1-p)*8);g.fillStyle="#020a05ee";g.fillRect(0,0,W,H);g.font="17px VT";g.textAlign="center";
    const signs="ｱｲｳｴｵｶｷｸｹｺ0123456789<>*+";
    for(let c=0;c<W/14;c++){const head=(S.t*(9+rnd(c)*14)+rnd(c+3)*60)%(H/15+24);
      for(let k=0;k<18;k++){const y=Math.floor(head-k);if(y<0)continue;g.globalAlpha=(1-k/18)*Math.min(1,p*8,(1-p)*8);g.fillStyle=k?"#41ff7f":"#e8fff0";g.fillText(signs[Math.floor(rnd(c*9+y+Math.floor(S.t*3))*signs.length)],c*14+7,y*15)}}
    const lines=["> reality check ........ ok","> meetings that could be an email: all","> there is no spoon. there is coffee."],show=clamp((p-.2)/.55)*lines.join("").length;let used=0;
    g.globalAlpha=Math.min(1,(1-p)*8);
    if(p>.18){g.fillStyle="#020a05";g.fillRect(W/2-190,H/2-46,380,92);g.strokeStyle="#1d5a35";g.strokeRect(W/2-190,H/2-46,380,92);
      lines.forEach((l,i)=>{words(g,l.slice(0,Math.max(0,show-used)),W/2-174,H/2-24+i*24,"20px VT","#7dffa4","left");used+=l.length})}
  }}
});

const robotFace=(g,x,y,s,S,mood=0)=>at(g,x,y,0,s,()=>{
  g.fillStyle="#0d1214";g.beginPath();g.roundRect(-30,-13,60,26,9);g.fill();g.strokeStyle="#59626b";g.lineWidth=1;g.stroke();
  const a=Math.atan2(S.py-y,S.px-x),d=Math.min(4,Math.hypot(S.px-x,S.py-y)/40),shut=S.t%5.3<.14;
  g.shadowColor="#5ff0d0";g.shadowBlur=8;g.strokeStyle=g.fillStyle="#5ff0d0";g.lineWidth=2.6;g.lineCap="round";
  for(const e of [-12,12]){if(mood||shut){g.beginPath();mood?g.arc(e,2,5,Math.PI*1.1,Math.PI*1.9):(g.moveTo(e-4,0),g.lineTo(e+4,0));g.stroke()}else oval(g,e+Math.cos(a)*d*1.3,Math.sin(a)*d*.8,4.4,5.4)}
  g.shadowBlur=0;
});
add("robot",{
  back(g,w,h,S){ // A status rail: one lamp a second, and gears that follow the volume.
    g.globalAlpha=.55;for(let i=0;i<24;i++)dot(g,w/2-115+i*10,h-9,1.8,i<Math.floor(S.t)%25?"#5ff0d0":"#171a1d");
    g.globalAlpha=.16;g.strokeStyle="#eef2f3";g.lineWidth=3;
    for(const [x,r,d] of [[w-46,30,1],[w-94,20,-1.5]])at(g,x,h-52,S.t*d*(.1+S.volume),1,()=>{g.beginPath();g.arc(0,0,r*.72,0,TAU);g.stroke();for(let i=0;i<8;i++){g.rotate(TAU/8);g.fillStyle="#eef2f3";g.fillRect(-3,-r,6,r*.3)}});
  },
  front(g,W,H,S,box){if(box&&box.w>300)robotFace(g,box.x+box.w/2,box.y+21,.92,S)},
  egg:{word:"dance",ms:7000,
    draw(g,W,H,p,S,box){
      const up=ease(p*6)*ease((1-p)*6),b=S.t*7.5,x=W/2+Math.sin(b/4)*70,y=H+130-up*230,sway=Math.sin(b);
      for(let i=0;i<6;i++){g.globalAlpha=.13*up;poly(g,[[W/2,0],[W/2+Math.sin(b/6+i)*W,H],[W/2+Math.sin(b/6+i+.18)*W,H]],["#5ff0d0","#ff8a2b","#ff4b9a"][i%3])}
      g.globalAlpha=1;
      at(g,x,y,sway*.09,1.25,()=>{
        const metal=fade(g,0,-30,0,60,"#8b97a2","#4a545e");
        for(const s of [-1,1]){at(g,s*36,8,s*(-1.2+Math.sin(b+s)*1.1),1,()=>{g.fillStyle="#59626b";g.fillRect(-6,0,12,42);dot(g,0,46,9,"#ff8a2b")});g.fillStyle="#59626b";g.fillRect(s*15-6,52,12,38+s*sway*7);g.fillStyle="#2b3036";g.fillRect(s*15-11,88+s*sway*7,22,9)}
        g.fillStyle=metal;g.beginPath();g.roundRect(-30,-4,60,60,12);g.fill();g.beginPath();g.roundRect(-38,-58,76,50,16);g.fill();
        line(g,[[0,-58],[0,-74]],"#59626b",3);dot(g,0,-77,5,sway>0?"#ff8a2b":"#5ff0d0");
        robotFace(g,0,-34,1,{...S,px:0,py:0,t:1},1);for(let i=0;i<5;i++){const k=4+16*Math.abs(Math.sin(b+i*1.3));g.fillStyle="#5ff0d0";g.fillRect(-18+i*8,42-k,5,k)}
      });
      for(let i=0;i<7;i++){const q=(p*4+rnd(i))%1;g.globalAlpha=(1-q)*up;words(g,"♪♫"[i%2],W*(.18+.64*rnd(i+3)),H-q*H*.8,"900 26px Doto","#5ff0d0")}
  }}
});

const runner=(g,x,y,s,step,ink)=>at(g,x,y,0,s,()=>{ // An LCD figure: only fixed segments.
  g.strokeStyle=g.fillStyle=ink;g.lineWidth=3.4;g.lineCap="round";dot(g,2,-24,4.2);
  const legs=[[[0,-8],[8,-3],[6,6],[0,-8],[-7,-1],[-14,-3]],[[0,-8],[3,0],[2,7],[0,-8],[-3,0],[-9,4]],[[0,-8],[7,-6],[12,2],[0,-8],[-5,1],[-11,5]]][step%3];
  line(g,[[2,-19],[0,-8]],ink,4);line(g,legs,ink,3);line(g,step%2?[[-7,-10],[1,-17],[9,-12]]:[[-4,-8],[1,-17],[8,-18]],ink,2.6);
});
add("watch",{
  back(g,w,h,S){ // Sixty second marks along the case, and a runner who covers them.
    const n=60,s=Math.floor(new Date().getSeconds()),span=w-60;
    for(let i=0;i<n;i++){g.globalAlpha=i<=s?.8:.1;g.fillStyle="#17200f";g.fillRect(30+i*span/n,h-14,span/n-2.4,i%5?4:7)}
    if(h>300){g.globalAlpha=.75;runner(g,30+(s+.5)*span/n,h-24,.62,Math.floor(S.t*6),"#17200f")}
  },
  egg:{word:"light",ms:6200,draw(g,W,H,p,S,box){ // The night light and the alarm nobody could switch off.
    const k=Math.min(1,p*14,(1-p)*8),b=box||{x:0,y:0,w:W,h:H};
    g.globalAlpha=k*.8;g.globalCompositeOperation="multiply";g.fillStyle="#35f0dc";g.fillRect(b.x,b.y,b.w,b.h);g.globalCompositeOperation="source-over";
    g.globalAlpha=k*.55;glow(g,b.x+b.w/2,b.y+b.h/2,b.w*.7,"#9ffff0cc","#35f0dc00");g.globalAlpha=k;
    const cy=b.y+b.h/2;g.fillStyle="#bff7e4";g.fillRect(W/2-150,cy-62,300,124);g.strokeStyle="#0d2a28";g.lineWidth=4;g.strokeRect(W/2-150,cy-62,300,124);
    g.globalAlpha=k*.09;words(g,"88:88",W/2,cy-18,"44px Seg","#0d2a28");g.globalAlpha=k;
    words(g,clock().slice(0,5),W/2,cy-18,"44px Seg","#0d2a28");
    if(Math.floor(S.t*4)%4<2)words(g,"BEEP BEEP",W/2,cy+24,"700 17px Saira","#0d2a28");
    words(g,"HOLD ANY THREE BUTTONS FOREVER",W/2,cy+46,"600 11px Saira","#0d2a28");
    for(let i=0;i<4;i++)runner(g,(b.x+((p*2.2+i*.25)%1)*b.w),b.y+b.h-26,1.2,Math.floor(S.t*9)+i,"#0d2a28");
  }}
});
}
