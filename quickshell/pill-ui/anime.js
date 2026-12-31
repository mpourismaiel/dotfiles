// Original art in the mood of four well-known series. No characters or logos.
{
const {add,TAU,rnd,clamp,mix,ease,bounce,dot,oval,poly,line,at,fade,glow,words,hills}=Scenes;
const curve=(g,pts,stroke,width)=>{if(pts.length<2)return;g.beginPath();g.moveTo(...pts[0]);for(let i=1;i<pts.length-1;i++)g.quadraticCurveTo(...pts[i],(pts[i][0]+pts[i+1][0])/2,(pts[i][1]+pts[i+1][1])/2);g.lineTo(...pts.at(-1));g.strokeStyle=stroke;g.lineWidth=width;g.lineCap=g.lineJoin="round";g.stroke()};

/* BLACK SWORDSMAN: ink, iron and an eclipse that closes before a meeting. */
const slab=(g,x,y,a,s,shine="#8e8a86")=>at(g,x,y,a,s,()=>{ // Too big to be called a sword.
  poly(g,[[-9,-92],[9,-100],[10,0],[-10,0]],"#1c1a1c");poly(g,[[-9,-92],[-3,-95],[-3,0],[-10,0]],shine);line(g,[[4,-90],[5,-6]],"#4a4648",1);
  for(let i=0;i<5;i++)line(g,[[-9,-80+i*17],[-5-rnd(i)*3,-76+i*17]],"#0c0a0b",1.4);
  g.fillStyle="#3a3536";g.fillRect(-15,0,30,5);g.fillStyle="#5b1a18";g.fillRect(-3,5,6,24);for(let i=0;i<4;i++)line(g,[[-3,9+i*5],[3,12+i*5]],"#1c1a1c",1.4);dot(g,0,31,4,"#3a3536");
});
add("swordsman",{
  egg:{word:"eclipse",ms:5600,
    draw(g,W,H,p,S,box){
      const b=box||{x:0,y:0,w:W,h:H},x0=b.x-60,y0=b.y+b.h*.72+30,x1=b.x+b.w+60,y1=b.y+b.h*.28-30,q=clamp((p-.15)/.05);
      const f=clamp(1-Math.abs(p-.2)*24);g.globalAlpha=f;g.fillStyle="#fff";g.fillRect(0,0,W,H);g.globalAlpha=1;
      if(p<.2)slab(g,mix(x0,x1,ease(q)),mix(y0,y1,ease(q)),mix(-.6,1.15,ease(p/.2)),2.1,"#cfc8c0");
      if(q>0&&p<.86){const k=1-clamp((p-.2)/.5),X=mix(x0,x1,q),Y=mix(y0,y1,q);g.globalAlpha=k;poly(g,[[x0,y0],[mix(x0,X,.5),mix(y0,Y,.5)-15*k],[X,Y],[mix(x0,X,.5),mix(y0,Y,.5)+15*k]],"#fff");line(g,[[x0,y0],[X,Y]],"#e02a26",2);
        for(let i=0;i<70;i++){const u=rnd(i),t=ease((p-.18)/.4),d=(rnd(i+3)-.5)*190*t;g.globalAlpha=k*.95;dot(g,mix(x0,x1,u)+d*.4,mix(y0,y1,u)+d+t*t*50,1+rnd(i+8)*6*(1-t*.5),i%3?"#0a0607":"#a01216")}}
      if(p>.34&&p<.8){g.globalAlpha=Math.min(1,(p-.34)*14,(.8-p)*14);words(g,"It was more like a heap of tasks.",W/2,b.y+b.h/2,"25px Pirata","#f3e9dc")}
    }}
});

/* GRAND VOYAGE: a sea chart, a small ship, and mail in bottles. */
const hat=(g,x,y,s,a=0)=>at(g,x,y,a,s,()=>{oval(g,0,0,26,7.5,"#c98f35");oval(g,0,-1.5,26,6.6,"#f0c25a");g.beginPath();g.moveTo(-14,-2);g.bezierCurveTo(-14,-23,14,-23,14,-2);g.quadraticCurveTo(0,3,-14,-2);g.fillStyle="#f0c25a";g.fill();g.beginPath();g.moveTo(-14.4,-6);g.quadraticCurveTo(0,0,14.4,-6);g.lineTo(14,-1.6);g.quadraticCurveTo(0,4,-14,-1.6);g.fillStyle="#c62f2b";g.fill();for(let i=0;i<4;i++)line(g,[[-9+i*6,-15+Math.abs(i-1.5)],[-10+i*6.6,-8]],"#c98f3588",1)});
const ship=(g,x,y,s,a,t)=>at(g,x,y,a,s,()=>{
  poly(g,[[-34,-9],[36,-9],[25,9],[-25,9]],"#7a4524");poly(g,[[-34,-9],[36,-9],[34,-5],[-31,-5]],"#d9a44a");line(g,[[34,-9],[48,-17]],"#7a4524",3);for(let i=0;i<4;i++)dot(g,-19+i*12,1,2,"#3a1f10");
  for(const [m,hgt,wd] of [[-13,44,15],[11,56,19]]){line(g,[[m,-9],[m,-hgt-8]],"#5a321a",2.6);const puff=4+Math.sin(t*1.3+m)*2;g.beginPath();g.moveTo(m-wd,-hgt);g.lineTo(m+wd,-hgt);g.quadraticCurveTo(m+wd+puff,-hgt+17,m+wd-2,-17);g.quadraticCurveTo(m,-11-puff,m-wd+2,-17);g.quadraticCurveTo(m-wd+puff,-hgt+17,m-wd,-hgt);g.fillStyle="#fff8e6";g.fill();g.strokeStyle="#c9b48a";g.lineWidth=1;g.stroke()}
  hat(g,11,-32,.45);const f=Math.sin(t*6)*2;poly(g,[[11,-64],[27,-60+f],[11,-55]],"#c62f2b");
});
const swell=(g,w,h,y,c,edge,t,k,size)=>{g.beginPath();g.moveTo(0,h);for(let x=0;x<=w+6;x+=6)g.lineTo(x,y+Math.sin(x*.022*size+t*k)*4+Math.sin(x*.051*size-t*k*1.4)*2);g.lineTo(w,h);g.closePath();g.fillStyle=c;g.fill();g.beginPath();for(let x=0;x<=w+6;x+=6){const Y=y+Math.sin(x*.022*size+t*k)*4+Math.sin(x*.051*size-t*k*1.4)*2;x?g.lineTo(x,Y):g.moveTo(x,Y)}g.strokeStyle=edge;g.lineWidth=1.8;g.stroke()};
add("voyage",{
  back(g,w,h,S){
    g.fillStyle="#efdfb8";g.fillRect(0,0,w,h);glow(g,w/2,h*.4,w*.8,"#fff3d400","#b9894466");
    g.globalAlpha=.16;g.strokeStyle="#6d4420";g.lineWidth=1;for(let i=1;i<8;i++){line(g,[[w*i/8,0],[w*i/8,h]],"#6d4420",.7);line(g,[[0,h*i/6],[w,h*i/6]],"#6d4420",.7)}
    for(let i=0;i<7;i++){const x=rnd(i+S.day)*w,y=rnd(i+S.day+4)*h*.8;g.beginPath();for(let a=0;a<=13;a++){const r=(17+26*rnd(i+2))*(.75+.4*rnd(i*13+a%13));g.lineTo(x+Math.cos(a/13*TAU)*r*1.4,y+Math.sin(a/13*TAU)*r)}g.fillStyle="#a7793f";g.fill();g.stroke()}
    g.globalAlpha=.3;const route=[];for(let i=0;i<=40;i++)route.push([w*(.06+.88*i/40),h*(.5+.25*Math.sin(i*.24+S.day))]);
    g.setLineDash([7,8]);line(g,route,"#8c1f1a",2);g.setLineDash([]);const end=route[40];line(g,[[end[0]-8,end[1]-8],[end[0]+8,end[1]+8]],"#8c1f1a",3.5);line(g,[[end[0]+8,end[1]-8],[end[0]-8,end[1]+8]],"#8c1f1a",3.5);
    g.globalAlpha=1;const night=S.night,sea=h-S.stage*.5,x=w*(.08+.84*((S.hour+S.t/3600)%24)/24); // The ship crosses the page once a day.
    for(let i=0;i<3;i++){const q=(S.t*.012+i/3)%1,X=mix(w+60,-60,q),Y=h-S.stage*(.86+.1*i);g.globalAlpha=.75;for(const [a,b,r] of [[-15,0,9],[0,-5,13],[15,0,9]])dot(g,X+a,Y+b,r,"#fffaf0")}
    g.globalAlpha=1;swell(g,w,h,sea-3,night?"#2c5f7e":"#5fb3c4","#fff8e6aa",S.t,.8,.8);
    const tilt=Math.sin(S.t*1.1)*.06;ship(g,x,sea+3+Math.sin(S.t*1.4)*2,.62*S.stage/72+.1,tilt,S.t);
    swell(g,w,h,sea+9,night?"#1f4a69":"#358fa8","#fff8e6bb",S.t,-1.1,1);
    for(let i=0;i<Math.min(6,S.alerts);i++){const X=(w*(.18+.15*i)+S.t*3)%w,Y=sea+15+Math.sin(S.t*1.6+i*2)*3;at(g,X,Y,-.5+Math.sin(S.t*1.2+i)*.2,.85,()=>{g.fillStyle="#cdeecbcc";g.beginPath();g.roundRect(-9,-5,18,10,4);g.fill();g.fillRect(8,-2.4,7,4.8);g.fillStyle="#fff8e6";g.fillRect(-5,-2.5,10,5);g.fillStyle="#8a5a2e";g.fillRect(14,-2.8,4,5.6)})}
    swell(g,w,h,sea+20,night?"#153650":"#1f6f8c","#fff8e688",S.t,1.5,1.2);
  },
  notch(g,W,H,S,box){if(box)hat(g,W/2+S.camera.w*.5-9,S.camera.h+1,.92,.16+Math.sin(S.t*1.1)*.03)},
  egg:{word:"meat",ms:5800,
    draw(g,W,H,p,S,box){ // An arm that should not be able to do that.
      const b=box||{x:W*.2,y:0,w:W*.6,h:H},y=b.y+b.h*.45,back=p<.2,reach=back?mix(-40,30,p/.2):p<.4?mix(30,b.x+12,ease((p-.2)/.17)):p<.46?b.x+60:mix(b.x+60,-90,ease((p-.46)/.16)),wob=back?0:Math.sin(p*160)*7*clamp((.62-p)*5),thick=back?23:15;
      if(p<.63){const arm=[];for(let i=0;i<=14;i++){const q=i/14;arm.push([mix(-20,reach-14,q),y+Math.sin(q*Math.PI*2)*wob])}curve(g,arm,"#7a4524",thick+4);curve(g,arm,"#f2bd8c",thick);
        curve(g,arm.slice(0,3),"#c62f2b",thick+9);at(g,reach,y,0,1.35,()=>{g.fillStyle="#7a4524";g.beginPath();g.roundRect(-20,-19,40,38,12);g.fill();g.fillStyle="#f2bd8c";g.beginPath();g.roundRect(-18,-17,36,34,11);g.fill();for(let i=0;i<3;i++)line(g,[[6,-8+i*8],[17,-8+i*8]],"#b77a4c",1.7);g.beginPath();g.roundRect(-9,8,19,11,5);g.fillStyle="#f2bd8c";g.fill();g.strokeStyle="#b77a4c";g.stroke()})}
      if(p>.39&&p<.58){const k=1-clamp((p-.42)/.16),X=b.x+50;g.globalAlpha=k;for(let i=0;i<18;i++){const a=i/18*TAU,r=80+70*rnd(i);poly(g,[[X+Math.cos(a-.07)*38,y+Math.sin(a-.07)*38],[X+Math.cos(a)*r*(1.5-k*.5),y+Math.sin(a)*r*(1.5-k*.5)],[X+Math.cos(a+.07)*38,y+Math.sin(a+.07)*38]],i%2?"#f0c25a":"#c62f2b")}at(g,X+100,y-66,-.14,1.4-k*.3,()=>{g.lineWidth=9;g.strokeStyle="#fff8e6";g.font="52px Rye";g.textAlign="center";g.textBaseline="middle";g.lineJoin="round";g.strokeText("BONK!",0,0);words(g,"BONK!",0,-0,"52px Rye","#c62f2b")})}
      if(p>.63){const k=Math.min(1,(p-.63)*10,(1-p)*10);at(g,W/2,H/2,-.03,ease(k),()=>{const w=218,h=Math.min(250,H*.88),t=-h/2;g.shadowColor="#0007";g.shadowBlur=18;g.fillStyle="#e9d3a0";g.fillRect(-w/2,t,w,h);g.shadowBlur=0;g.strokeStyle="#5a371a";g.lineWidth=2;g.strokeRect(-w/2+7,t+7,w-14,h-14);words(g,"WANTED",0,t+h*.13,h*.135+"px Rye","#4a2c14");g.fillStyle="#6fb0bd";g.fillRect(-w/2+22,t+h*.23,w-44,h*.4);hat(g,0,t+h*.5,2.2);words(g,"FOR SKIPPING MEETINGS",0,t+h*.72,h*.05+"px Rye","#4a2c14");words(g,(S.tasks*30+S.alerts*7+1)+",000,000 -",0,t+h*.86,h*.09+"px Rye","#4a2c14")})}
    }}
});

/* BEYOND THE WALL: something is standing behind it. */
function giant(g,x,y,s,t,awake){at(g,x,y,0,s,()=>{
  const skin="#c27f63";g.fillStyle=skin;g.beginPath();g.moveTo(-46,60);g.bezierCurveTo(-54,-10,-44,-58,0,-60);g.bezierCurveTo(44,-58,54,-10,46,60);g.fill();
  for(let i=0;i<9;i++){const X=-38+i*9.5;line(g,[[X,-46+Math.abs(i-4)*5],[X*.8,-14]],"#8f4736",3)}for(const e of [-1,1]){for(let i=0;i<4;i++)line(g,[[e*(20+i*6),4+i*2],[e*(14+i*5),44]],"#8f4736",3.2);oval(g,e*19,-10,12,9,"#2a0f0c");const lit=awake?1:.45;g.globalAlpha=lit;dot(g,e*19,-10,4.5+Math.sin(t*3)*.5,"#ffd36b");g.globalAlpha=1;line(g,[[e*8,-20],[e*31,-26]],"#8f4736",5)}
  g.fillStyle="#f0e3cd";g.beginPath();g.roundRect(-27,20,54,24,6);g.fill();line(g,[[-27,32],[27,32]],"#6b2c22",2);for(let i=1;i<8;i++)line(g,[[-27+i*6.8,21],[-27+i*6.8,43]],"#8f6a55",1.3);
})}
const steam=(g,x,y,t,n,spread,c="#ffffff")=>{for(let i=0;i<n;i++){const q=(t*(.16+.1*rnd(i))+rnd(i+5))%1;g.globalAlpha=.5*Math.sin(q*Math.PI);glow(g,x+(rnd(i+2)-.5)*spread+Math.sin(t+i)*8,y-q*66,14+q*26,c,c+"00")}g.globalAlpha=1};
const scout=(g,x,y,s,a,t)=>at(g,x,y,a,s,()=>{const f=Math.sin(t*9)*3;poly(g,[[-3,-9],[-29,-6+f],[-23,1],[-31,9-f],[-2,9]],"#3f6b4a");poly(g,[[-3,-9],[-16,-7+f*.5],[-13,4],[-2,9]],"#578a62");g.lineCap="round";line(g,[[0,-6],[1,7]],"#caa57a",7);line(g,[[1,7],[-7,16]],"#f1ece0",4);line(g,[[1,7],[6,16]],"#f1ece0",4);line(g,[[-7,16],[-10,19]],"#4a2f1f",4);line(g,[[6,16],[4,20]],"#4a2f1f",4);dot(g,2,-13,5,"#f0c8a0");g.beginPath();g.arc(2,-14.5,5.4,Math.PI*.9,Math.PI*2.05);g.fillStyle="#3b2a22";g.fill();line(g,[[1,-4],[13,-9]],"#caa57a",3.4);line(g,[[13,-9],[31,-17]],"#eef3f5",1.8);line(g,[[-1,-3],[10,4]],"#caa57a",3.4);line(g,[[10,4],[29,8]],"#eef3f5",1.8)});
add("walls",{
  back(g,w,h,S){
    const n=S.night;g.fillStyle=n?fade(g,0,0,0,h,"#141a1c","#2a2f2b","#5d4636"):fade(g,0,0,0,h,"#1c2526","#3c4843","#b08a5c");g.fillRect(0,0,w,h);
    const top=h-S.stage*.62,k=S.stage/72,up=S.alerts>=4||S.soon!=null,rise=up?1:.36+.05*Math.sin(S.t*.4),gx=w*.7;
    glow(g,gx,top,190*k,n?"#e0935566":"#ffd89a77","#ffd89a00");steam(g,gx,top+6,S.t,16,170*k,"#f7eadb");
    giant(g,gx,top+52*k-rise*46*k,.82*k,S.t,up);
    for(let i=0;i<4;i++)oval(g,gx-34*k+i*12*k,top+3-(up?3*k:-9),5*k,9*k,"#a9664e");
    g.fillStyle=fade(g,0,top,0,h,"#a59a86","#6f6757");g.fillRect(0,top,w,h);g.fillStyle="#bdb29c";g.fillRect(0,top,w,5);g.fillStyle="#4c463a";g.fillRect(0,top+5,w,1.6);
    for(let y=top+15,r=0;y<h;y+=12,r++){line(g,[[0,y],[w,y]],"#5a524466",1.1);for(let x=(r%2)*17;x<w;x+=34)line(g,[[x+rnd(x+r)*5,y-12],[x+rnd(x+r)*5,y]],"#5a524455",1)}
    for(let i=0;i<Math.ceil(w/150);i++){const x=40+i*150;g.fillStyle="#857c69";g.fillRect(x,top-4,13,h);g.fillStyle="#9c927d";g.fillRect(x-3,top-8,19,6);dot(g,x+6.5,top-15,3.2+Math.sin(S.t*11+i)*.7,"#ffb347");line(g,[[x+6.5,top-8],[x+6.5,top-12]],"#3b2a22",2)}
    const gate=w*.22;g.fillStyle="#3b352b";g.beginPath();g.moveTo(gate-20,h);g.lineTo(gate-20,top+34*k);g.arc(gate,top+34*k,20,Math.PI,0);g.lineTo(gate+20,h);g.fill();for(let i=-2;i<3;i++)line(g,[[gate+i*7,top+20*k],[gate+i*7,h]],"#8d8472",1.6);
    for(let i=0;i<5;i++){const q=(S.t*.022+rnd(i))%1,x=mix(-20,w+20,q),y=h-S.stage*(1.05+.3*rnd(i+2)),f=3*Math.sin(S.t*6+i);g.globalAlpha=.7;line(g,[[x-6,y-f],[x,y],[x+6,y-f]],"#e9e2d2",1.4)}
  },
  wide:true, // The swing needs the width of the page.
  notch(g,W,H,S,box){ // A scout swings from the notch on two cables.
    if(!box)return;
    const cycle=S.t%16;if(cycle>5.4||S.t<1)return;
    const q=cycle/5.4,dir=Math.floor(S.t/16)%2?-1:1,a=mix(-1.25,1.25,.5-.5*Math.cos(q*Math.PI)),len=box.w*.38,drop=v=>S.camera.h+4+Math.cos(v)*22,x=W/2+Math.sin(a)*len*dir,y=drop(a); // Stays beside the page title.
    line(g,[[W/2-S.camera.w*.3,S.camera.h],[x,y]],"#d9d4c699",.9);line(g,[[W/2+S.camera.w*.3,S.camera.h],[x,y]],"#d9d4c699",.9);
    for(let i=1;i<7;i++){const A=a-i*.05;g.globalAlpha=.18*(1-i/7);dot(g,W/2+Math.sin(A)*len*dir,drop(A),4+i*1.5,"#fff")}g.globalAlpha=1;
    scout(g,x,y,.92,a*.6*dir,S.t);
  },
  egg:{word:"titan",ms:7400,
    draw(g,W,H,p,S,box){
      const b=box||{x:0,y:0,w:W,h:H},f=clamp(1-Math.abs(p-.165)*40);
      if(p>.13&&p<.2){let x=W*.5,y=0;const z=[[x,y]];while(y<b.y+b.h*.55){x+=(rnd(z.length*7)-.5)*70;y+=24;z.push([x,y])}line(g,z,"#ffe27a",7);line(g,z,"#fff",3)}
      g.globalAlpha=f*.9;g.fillStyle="#ffeeb0";g.fillRect(0,0,W,H);g.globalAlpha=1;
      if(p>.17){const up=ease((p-.17)/.2)*(p>.74?1-ease((p-.74)/.16):1),s=Math.min(3.1,b.h/145),foot=b.y+b.h;g.save();g.beginPath();g.rect(0,b.y+4,W,b.h+6);g.clip();giant(g,W/2,foot+62*s-up*(b.h*.62+20),s,S.t*2,1);steam(g,W/2,foot-10,S.t*1.6,30,b.w*.9);g.restore();
        for(const e of [-1,1])for(let i=0;i<4;i++){const x=W/2+e*(b.w*.3+i*23),y=foot+36-up*50;g.fillStyle="#c27f63";g.beginPath();g.roundRect(x-10,y,20,60,10);g.fill();g.fillStyle="#e8c3a5";g.beginPath();g.roundRect(x-6,y+4,12,14,5);g.fill()}
        for(let i=0;i<20;i++){const q=clamp((p-.42)/.3);if(q<=0||q>=1)break;g.fillStyle=i%2?"#a59a86":"#6f6757";at(g,b.x+rnd(i)*b.w,foot-20-Math.sin(q*Math.PI)*b.h*.5*rnd(i+4)+q*60,q*9*rnd(i),1,()=>g.fillRect(-8,-6,8+rnd(i)*14,12))}}
      if(p>.5&&p<.76)words(g,"“Is this a bad time?”",W/2,b.y+30,"700 24px Grenze","#fff3d8");
      if(p>.88){g.globalAlpha=Math.min(1,(p-.88)*20,(1-p)*20);words(g,"Wall status: fine. Probably.",W/2,b.y+b.h/2,"700 22px Grenze","#fff3d8")}
    }}
});

/* BREATH BLADE: the pointer is the sword. Water by day, flame in the evening. */
let trail=[];
const breath=hour=>hour>=17||hour<5?["#ffefb0","#ff9a2e","#f0402c","#7a1230"]:["#eafcff","#5fe3ff","#1b86ff","#123a9c"];
function ribbon(g,pts,c,width,t){ // Layers of brush strokes with curls of foam along the edge.
  if(pts.length<3)return;
  g.shadowColor=c[1];g.shadowBlur=18;curve(g,pts,c[3]+"cc",width);g.shadowBlur=0;
  const off=(k)=>pts.map(([x,y],i)=>{const [a,b]=pts[Math.max(0,i-1)],[d,e]=pts[Math.min(pts.length-1,i+1)],l=Math.hypot(d-a,e-b)||1;return [x-(e-b)/l*k,y+(d-a)/l*k]});
  curve(g,off(width*.16),c[2],width*.62);curve(g,off(-width*.1),c[1],width*.3);curve(g,off(-width*.27+Math.sin(t*4)*1),c[0],Math.max(1,width*.09));curve(g,off(width*.33),c[0]+"cc",Math.max(1,width*.06));
  off(-width*.52).forEach(([x,y],i)=>{if(i%3)return;const r=width*(.1+.08*rnd(i));dot(g,x+Math.sin(t*3+i)*2,y,r,c[0]);dot(g,x+r*1.5,y+r*.6,r*.6,c[1])});
}
const katana=(g,x,y,a,s,c)=>at(g,x,y,a,s,()=>{g.shadowColor=c[1];g.shadowBlur=16;g.beginPath();g.moveTo(0,-2.6);g.quadraticCurveTo(70,-8,132,-17);g.quadraticCurveTo(76,0,0,3.4);g.fillStyle=c[1];g.fill();g.shadowBlur=0;g.beginPath();g.moveTo(0,-2.6);g.quadraticCurveTo(70,-8,132,-17);g.quadraticCurveTo(72,-5,0,-.2);g.fillStyle="#f6fdff";g.fill();oval(g,-1,0,3.4,8.5,"#d8a945");g.fillStyle="#171b33";g.fillRect(-36,-3.4,33,6.8);for(let i=0;i<5;i++)poly(g,[[-33+i*6.4,0],[-30+i*6.4,-3],[-27+i*6.4,0],[-30+i*6.4,3]],"#e9f0ff")});
add("breath",{
  egg:{word:"breathe",ms:7000,
    draw(g,W,H,p,S,box){ // A dragon of the hour's element circles the page once.
      const b=box||{x:W*.2,y:0,w:W*.6,h:H},c=breath(S.hour),cx=b.x+b.w/2,cy=b.y+b.h/2,rx=b.w*.46,ry=b.h*.4,head=p*1.36*TAU-Math.PI*.9,pts=[],n=46,gone=clamp((p-.72)/.2);
      g.globalAlpha=.4*Math.min(1,p*8,(1-p)*6);g.fillStyle="#040817";g.beginPath();g.roundRect(b.x,b.y,b.w,b.h,16);g.fill();g.globalAlpha=1-gone;
      for(let i=n;i>=0;i--){const a=head-i*.085;if(i*.085>p*9)continue;const wave=Math.sin(a*6-p*20)*b.h*.05;pts.push([cx+Math.cos(a)*(rx+wave),cy+Math.sin(a)*(ry+wave)])}
      if(pts.length>4){
        ribbon(g,pts,c,Math.min(46,b.h*.12),S.t);
        const [x,y]=pts.at(-1),[X,Y]=pts.at(-3),a=Math.atan2(y-Y,x-X),up=Math.cos(a)<0?-1:1;at(g,x,y,a,[1.5,1.5*up],()=>{g.shadowColor=c[1];g.shadowBlur=20;
          poly(g,[[-22,-17],[6,-19],[27,-10],[46,-9],[44,0],[20,3],[-20,17]],c[2]);poly(g,[[-6,6],[18,7],[39,11],[14,17],[-14,16]],c[3]);g.shadowBlur=0;poly(g,[[-22,-15],[4,-17],[24,-9],[2,-11]],c[1]);
          for(const k of [0,1])curve(g,[[-6+k*8,-17],[-20+k*8,-32],[-38+k*8,-34]],c[0],3.4);curve(g,[[40,-6],[54,2],[48,16+Math.sin(S.t*6)*4]],c[0],2);curve(g,[[36,-3],[44,10],[32,22]],c[0],1.7);for(let i=0;i<4;i++)poly(g,[[17+i*6,1],[20+i*6,7],[23+i*6,0]],"#fff");oval(g,9,-10,5,3,"#fff6c8");dot(g,11,-10,1.8,"#200")});
        for(let i=0;i<30;i++){const [u,v]=pts[Math.floor(rnd(i)*pts.length)],q=(S.t*1.4+rnd(i+3))%1;g.globalAlpha=(1-q)*(1-gone);dot(g,u+(rnd(i+5)-.5)*70*q,v+(rnd(i+6)-.5)*70*q,1+rnd(i)*3.4,c[i%2])}
      }
      const q=clamp((p-.7)/.05);if(q>0){const k=1-clamp((p-.76)/.18);g.globalAlpha=k;const x0=b.x-30,x1=b.x+b.w+30,arc=u=>[mix(x0,x1,u),cy+b.h*.32-Math.sin(u*Math.PI)*b.h*.62],up=[],low=[];for(let i=0;i<=24;i++){const u=i/24*q,[x,y]=arc(u);up.push([x,y]);low.unshift([x,y+Math.sin(i/24*Math.PI)*34*k])}g.shadowColor=c[1];g.shadowBlur=30;poly(g,[...up,...low],c[1]);g.shadowBlur=0;curve(g,up,"#fff",3)}
      if(p>.78){g.globalAlpha=Math.min(1,(p-.78)*12,(1-p)*10);words(g,"First form: closing the laptop",cx,cy,"25px Kaushan","#fff")}
    }}
});
}
