// Living worlds: ten themes whose scenery follows your day.
// S.stage is the height of the clear strip under the page where most of it happens.
{
const {add,TAU,rnd,clamp,mix,ease,bounce,dot,oval,poly,line,at,fade,glow,words,hills}=Scenes;

/* EVENT HORIZON: the notch is a black hole. */
const ringColours=["#fff6e0","#ffd08a","#ff9a4a","#d9486b","#7a3bb8"];
add("horizon",{
  egg:{word:"spaghetti",ms:5200,
    draw(g,W,H,p,S){
      const c=S.camera,k=Math.sin(clamp(p/.7)*Math.PI);g.globalAlpha=k;glow(g,W/2,c.h/2,120+160*k,"#ffb466aa","#7a3bb800");
      for(let i=0;i<90;i++){const q=(p*3+rnd(i))%1,a=rnd(i+2)*Math.PI+q*7,r=(1-q)*Math.max(W/2,H);g.globalAlpha=k*q;const x=W/2+Math.cos(a)*r,y=Math.abs(Math.sin(a))*r*.8;line(g,[[x,y],[mix(x,W/2,.06),mix(y,0,.06)]],ringColours[i%5],1.6)}
      if(p>.5&&p<.72){g.globalAlpha=1;words(g,"Time passed outside: "+Math.round((p-.5)/.22*47)+" years",W/2,Math.min(H-8,c.h+34),"500 14px Inter","#fff")}
      const f=clamp(1-Math.abs(p-.7)*22);g.globalAlpha=f;g.fillStyle="#fff";g.fillRect(0,0,W,H);
    }}
});

/* AQUARIUM: the water stands as high as the battery. */
const skins=[["#ff8a3c","#fff1d8"],["#ffd23f","#3c5aa6"],["#f25c8a","#ffd9e6"],["#6fd3ff","#ffffff"],["#b58bff","#ffe27a"]];
const fish=(g,x,y,s,dir,k,t,scared=0)=>at(g,x,y,Math.sin(t*2+k)*.06,[s*dir,s],()=>{
  const [a,b]=skins[k%5],wag=Math.sin(t*(7+6*scared)+k)*5;
  poly(g,[[-13,0],[-26,-10+wag],[-22,wag*.5],[-26,10+wag]],a);
  poly(g,[[-3,-8],[5,-17],[8,-7]],a);oval(g,0,0,16,10,a);
  g.save();g.beginPath();g.ellipse(0,0,16,10,0,0,TAU);g.clip();g.fillStyle=b;g.fillRect(-5,-11,4.5,22);g.fillRect(5,-11,3,22);g.restore();
  poly(g,[[0,2],[-7,9+wag*.4],[4,7]],b);dot(g,10,-2,3.1,"#fff");dot(g,10.8,-2,1.7,"#111");if(scared)dot(g,15,3,1.8,"#5a1f1f");
});
add("aquarium",{
  back(g,w,h,S){
    const level=h*(1-(.3+.66*S.battery)),surf=x=>level+Math.sin(x*.021+S.t*1.3)*3.5+Math.sin(x*.047-S.t*1.9)*1.8;
    g.fillStyle=S.night?"#0a1624":"#123247";g.fillRect(0,0,w,h);
    g.beginPath();g.moveTo(0,h);for(let x=0;x<=w+8;x+=8)g.lineTo(x,surf(x));g.lineTo(w,h);g.closePath();
    g.save();g.clip();g.fillStyle=S.night?fade(g,0,level,0,h,"#0d4760","#072a45","#051a30"):fade(g,0,level,0,h,"#1b8296","#0c5270","#06304d");g.fillRect(0,0,w,h);
    for(let i=0;i<6;i++){const x=w*(i/5)+Math.sin(S.t*.3+i)*30;g.globalAlpha=.05+.03*Math.sin(S.t*.8+i*2);poly(g,[[x,level],[x+34,level],[x-60,h],[x-150,h]],"#c8fff4")}
    g.globalAlpha=1;g.restore();
    g.beginPath();for(let x=0;x<=w+8;x+=8)x?g.lineTo(x,surf(x)):g.moveTo(x,surf(x));g.strokeStyle="#bff3ee88";g.lineWidth=1.6;g.stroke();
    const sand=h-13;g.fillStyle="#d8b67a";g.beginPath();g.moveTo(0,h);for(let x=0;x<=w+12;x+=12)g.lineTo(x,sand+Math.sin(x*.03)*3);g.lineTo(w,h);g.fill();
    for(let i=0;i<15;i++){ // Weed
      const x=rnd(i+S.day%5)*w,tall=22+rnd(i+4)*Math.max(20,S.stage*.7);g.beginPath();g.moveTo(x,sand+4);
      g.bezierCurveTo(x-7,sand-tall*.35,x+8+Math.sin(S.t*.9+i)*7,sand-tall*.65,x+Math.sin(S.t*.9+i)*11,sand-tall);g.strokeStyle=i%3?"#2f9e6a":"#7bc65a";g.lineWidth=3.4;g.lineCap="round";g.stroke();
    }
    const cx=w*.8;g.fillStyle="#8d7b9c";g.fillRect(cx-22,sand-28,44,32);for(const o of [-28,14]){g.fillRect(cx+o,sand-42,14,46);poly(g,[[cx+o-3,sand-42],[cx+o+7,sand-56],[cx+o+17,sand-42]],"#c25b7a")}
    oval(g,cx,sand+2,7,13,"#3d3147");dot(g,cx-21,sand-31,2.6,"#ffe9a8");dot(g,cx+21,sand-31,2.6,"#ffe9a8");
    for(let i=0;i<18;i++){const q=(S.t*(.07+.05*rnd(i))+rnd(i+3))%1,y=mix(sand,level+4,q);g.globalAlpha=.55;g.beginPath();g.arc(rnd(i+11)*w+Math.sin(S.t*2+i)*4,y,1.2+rnd(i)*2.6,0,TAU);g.strokeStyle="#d5fbff";g.lineWidth=1;g.stroke()}
    g.globalAlpha=1;const n=Math.min(9,2+S.alerts);
    for(let i=0;i<n;i++){ // One for each alert, and two who always live here.
      const dir=i%2?-1:1,pace=16+rnd(i+S.day)*24,span=w+120;let x=(rnd(i)*span+S.t*pace)%span-60;if(dir<0)x=w-x;
      const zone=Math.max(26,S.stage-24),y=Math.max(level+18,h-22-zone*rnd(i+8)+Math.sin(S.t*.9+i*2)*5),near=Math.hypot(S.px-x,S.py-y)<70;
      fish(g,x+(near?(x-S.px)*.6:0),y+(near?(y-S.py)*.4:0),.62+rnd(i+20)*.45,dir,i,S.t,near?1:0);
    }
  },
  egg:{word:"whale",ms:8600,
    draw(g,W,H,p,S,box){
      const s=Math.min(1.5,W/620),x=mix(-330*s,W+330*s,p),y=(box?box.y+box.h*.45:H*.5)+Math.sin(p*9)*16;
      at(g,x,y,Math.cos(p*9)*.05,s,()=>{
        const skin=fade(g,0,-80,0,90,"#4c7fa8","#1d3f63");g.fillStyle=skin;g.beginPath();g.moveTo(190,8);g.bezierCurveTo(180,-92,-40,-104,-190,-10);g.bezierCurveTo(-60,108,150,104,190,8);g.fill();
        g.fillStyle="#cfe3ec";g.beginPath();g.moveTo(188,14);g.bezierCurveTo(140,92,0,92,-70,48);g.bezierCurveTo(30,62,120,48,188,14);g.fill();
        for(let i=0;i<5;i++)line(g,[[150-i*32,38+i*3],[120-i*32,62-i]],"#9fbccb",1.6);
        const w=Math.sin(S.t*2.4)*18;poly(g,[[-180,-14],[-262,-54+w],[-240,-8+w*.5],[-266,30+w],[-180,6]],"#2b5479");
        poly(g,[[40,44],[-6,104-w*.7],[80,58]],"#2b5479");
        dot(g,138,-10,7,"#fff");dot(g,140,-9,4,"#111");g.beginPath();g.arc(154,14,15,.3,2.2);g.strokeStyle="#16324f";g.lineWidth=3;g.stroke();
        at(g,88,-72,.16,1,()=>{g.fillStyle="#15131a";g.fillRect(-30,-6,60,7);g.fillRect(-20,-46,40,42);g.fillStyle="#c23b4b";g.fillRect(-20,-15,40,7)});
      });
      for(let i=0;i<26;i++){const q=(p*2+rnd(i))%1;g.globalAlpha=.6*(1-q);dot(g,x-150*s+rnd(i)*330*s-q*60,y-60*s-q*H*.5,2+rnd(i+2)*5,"#d8fbff")}
      for(let i=0;i<8;i++){g.globalAlpha=1;fish(g,x+250*s+i*30+Math.sin(p*30+i)*6,y-60+rnd(i)*130,.8,1,i,S.t*1.6,1)}
      if(p>.4&&p<.6)words(g,"Good evening.",x+250*s,y-110*s,"500 17px Fredoka","#eafcff");
    }}
});

/* GIRIH: star patterns by the polygon method. A new one grows every day. */
const tilings=[ // [step x, step y, polygons as [x, y, sides, apothem, turn]] for edge length 1
  (()=>{const L=1+Math.SQRT2;return [L,L,[[0,0,8,L/2,0],[L/2,L/2,4,.5,Math.PI/4]]]})(),
  (()=>{const L=2+Math.sqrt(3),r=.5/Math.tan(Math.PI/3),d=L/Math.sqrt(3);return [L,L*Math.sqrt(3),[[0,0,12,L/2,0],[L/2,L*Math.sqrt(3)/2,12,L/2,0],
    ...[[L/2,d/2,1],[0,d,-1],[L/2,-d/2+L*Math.sqrt(3),-1],[0,L*Math.sqrt(3)-d,1]].map(([x,y,s])=>[x,y,3,r,s>0?-Math.PI/2:Math.PI/2])]]})(),
  (()=>{const L=Math.sqrt(3);return [L,3,[[0,0,6,L/2,0],[L/2,1.5,6,L/2,0]]]})()
];
const glazes=[["#0e2a5e","#19a7a0","#e0a83e","#f4ead2"],["#12343b","#d9824b","#2e9fb0","#f7e8cf"],["#2a1b4d","#4b8fe0","#e2b13c","#efe6fa"],["#0d3b33","#e3b23c","#3fb8a3","#f5efd8"]];
function girih(g,w,h,size,day,turn=0,grow=1){
  const [lx,ly,tiles]=tilings[day%3],angle=[1.02,1.13,.92,1.2,1.05][day%5],[base,a,b,strap]=glazes[day%4];
  g.fillStyle=base;g.fillRect(0,0,w,h);
  for(let j=-1;j*ly*size<h+size*4;j++)for(let i=-1;i*lx*size<w+size*4;i++)for(const [x,y,n,r,rot] of tiles){
    const ap=r*size,tan=Math.tan(Math.PI/n),s=ap*tan/(Math.cos(angle)+Math.sin(angle)*tan),px=ap-s*Math.sin(angle),py=s*Math.cos(angle),pr=Math.hypot(px,py),pa=Math.atan2(py,px);
    const X=(x+i*lx)*size,Y=(y+j*ly)*size,spin=rot+turn*(n%8?-1:1);g.beginPath();
    for(let k=0;k<n;k++){const q=spin+k*TAU/n;g.lineTo(X+Math.cos(q)*ap*grow,Y+Math.sin(q)*ap*grow);g.lineTo(X+Math.cos(q+pa)*pr*grow,Y+Math.sin(q+pa)*pr*grow)}
    g.closePath();g.fillStyle=n>=6?a:b;g.fill();g.strokeStyle=strap;g.lineWidth=size*.09;g.lineJoin="round";g.stroke();
    if(n>=6){dot(g,X,Y,ap*.2*grow,b);g.lineWidth=size*.045;g.stroke()}
  }
}
let girihArt,girihMark="";
add("girih",{
  back(g,w,h,S){
    const k=devicePixelRatio||1,mark=[Math.round(w),Math.round(h),S.day,S.page==="thumb"].join();let art=girihArt;
    if(mark!==girihMark||S.page==="thumb"){
      art=document.createElement("canvas");art.width=w*k;art.height=h*k;const c=art.getContext("2d");c.scale(k,k);girih(c,w,h,S.page==="thumb"?22:19,S.day);
      if(S.page!=="thumb"){girihArt=art;girihMark=mark}
    }
    const [base,a,b,strap]=glazes[S.day%4],top=h-S.stage;
    g.fillStyle=base;g.fillRect(0,0,w,h);
    g.save();g.beginPath();g.arc(w/2,0,Math.max(0,S.age*1500),0,TAU);g.clip(); // It grows outwards from the notch.
    g.globalAlpha=.13;g.drawImage(art,0,0,w,h);g.globalAlpha=1;
    g.beginPath();g.rect(0,top+6,w,S.stage);g.clip();g.drawImage(art,0,0,w,h);
    glow(g,clamp(S.px<-90?w*(.5+.4*Math.sin(S.t*.4)):S.px,0,w),h-S.stage/2,150,"#fff6d044","#fff6d000");
    g.restore();
    g.fillStyle=strap;g.fillRect(0,top+4,w,2);g.fillStyle=b;g.fillRect(0,top+8,w,1);
  },
  egg:{word:"infinity",ms:8000,draw(g,W,H,p,S,box){
    const b=box||{x:0,y:0,w:W,h:H},k=Math.min(1,p*7,(1-p)*7);
    g.beginPath();g.roundRect(b.x,b.y,b.w,b.h,18);g.clip();g.globalAlpha=k;
    g.translate(b.x+b.w/2,b.y+b.h/2);const z=1.2+1.5*Math.sin(p*Math.PI);g.rotate(p*1.1);g.scale(z,z);g.translate(-b.w*.75,-b.h*.9);
    girih(g,b.w*1.5,b.h*1.8,17,S.day+Math.floor(p*6),Math.sin(p*TAU*2)*.6,.82+.2*Math.sin(p*TAU*3));
  }}
});

/* POP-UP BOOK: cut paper that stands up when a page opens. */
const paper=(g,fn,lift=5)=>{g.save();g.shadowColor="#2d1a1055";g.shadowBlur=lift*1.4;g.shadowOffsetY=lift*.7;fn();g.restore()};
const plane=(g,x,y,s,a)=>at(g,x,y,a,s,()=>paper(g,()=>{poly(g,[[24,0],[-18,-13],[-9,0]],"#fffdf5");poly(g,[[24,0],[-9,0],[-14,11]],"#d9cdb4");poly(g,[[24,0],[-9,0],[-10,5]],"#b9aa8c")},3));
add("popup",{
  back(g,w,h,S){
    const night=S.night,up=i=>bounce((S.age-.12-i*.13)*1.9),far=(S.px<-90?0:(S.px/w-.5));
    g.fillStyle=night?"#e9dcc6":"#f7eedc";g.fillRect(0,0,w,h);
    for(let i=0;i<70;i++){g.globalAlpha=.05;g.fillStyle="#6b4a2c";g.fillRect(rnd(i)*w,rnd(i+5)*h,6+rnd(i)*14,.7)}
    g.globalAlpha=1;const floor=h,room=S.stage+26;
    const layer=(i,fill,base,height,seed)=>{const k=up(i);paper(g,()=>{g.translate(far*-(10+i*9),floor);g.scale(1,k);g.translate(0,-floor);hills(g,w+40,base,height,seed,fill,floor+4)},6)};
    at(g,w*.17+far*-6,floor-room*.62,0,up(0),()=>{line(g,[[0,-room*.5],[0,0]],"#b79d78",1);paper(g,()=>{if(night){g.beginPath();g.arc(0,0,15,.5,5.2);g.arc(6,-2,11,5,.8,true);g.fillStyle="#f2c14e";g.fill()}else{for(let i=0;i<10;i++){g.rotate(TAU/10);poly(g,[[-4,-15],[0,-24],[4,-15]],"#f08a4b")}dot(g,0,0,15,"#f6b93b")}},4)});
    layer(0,night?"#6f86b5":"#a8d5d0",floor-room*.36,room*.5,.6+S.day%9);
    layer(1,night?"#53659a":"#6fb79a",floor-room*.2,room*.42,2.2+S.day%7);
    for(let i=0;i<6;i++){const x=w*(.32+.11*i)+far*-22,k=up(1.6+i*.2),s=.75+rnd(i)*.4;at(g,x,floor-14,0,[s,s*k],()=>paper(g,()=>{g.fillStyle="#8a5a3a";g.fillRect(-2.5,-8,5,14);for(let j=0;j<3;j++)poly(g,[[-13+j*3,-7-j*10],[0,-26-j*10],[13-j*3,-7-j*10]],night?"#2f5d62":"#2f8f6b")},3))}
    layer(2,night?"#3b4777":"#e9785b",floor-room*.02,room*.3,4+S.day%5);
    const hx=w*.84+far*-34;at(g,hx,floor-8,0,[1,up(2.4)],()=>paper(g,()=>{g.fillStyle="#fff8ea";g.fillRect(-19,-28,38,32);poly(g,[[-25,-27],[0,-48],[25,-27]],"#c8452f");g.fillStyle=night?"#ffcf5a":"#7fc4d6";g.fillRect(-12,-20,9,10);g.fillStyle="#7a4a2c";g.fillRect(3,-17,9,21)},4));
    for(let i=0;i<Math.min(5,S.alerts);i++){const q=(S.t*(.045+.012*i)+i*.23)%1;plane(g,mix(-40,w+40,q),floor-room*(.62+.2*rnd(i))+Math.sin(q*14+i)*9,.8,-.12+Math.cos(q*14+i)*.2)}
  },
  egg:{word:"dragon",ms:7600,
    draw(g,W,H,p,S){
      const k=bounce(p*5)*ease((1-p)*7),n=13,base=H-24,pts=[];
      for(let i=0;i<=n;i++){const q=i/n;pts.push([W*(.12+.6*q),base-k*(H*.12+H*.42*q+Math.sin(q*9-p*26)*H*.09)])}
      paper(g,()=>{for(let i=0;i<n;i++){const [x,y]=pts[i],[X,Y]=pts[i+1],s=13+i*1.5;poly(g,[[x,y-s],[X,Y-s-1],[X,Y+s+1],[x,y+s]],i%2?"#d9432f":"#f0693f");poly(g,[[x,y-s],[(x+X)/2,Math.min(y,Y)-s-15],[X,Y-s]],"#f6b93b")}},7);
      const [x,y]=pts[n];at(g,x,y,Math.sin(p*26)*.12,1.25*k+.01,()=>{
        const jaw=.15+.2*Math.max(0,Math.sin(p*20));
        if(jaw>.2)for(let i=0;i<9;i++){const d=40+i*16;paper(g,()=>poly(g,[[d,10+Math.sin(i+p*60)*8],[d+30,-2+Math.cos(i*2+p*50)*(8+i*2)],[d+5,22+Math.sin(i*3+p*40)*(6+i*2)]],["#f6b93b","#f0693f","#fff1c4"][i%3]),2)}
        paper(g,()=>{at(g,0,6,jaw,1,()=>poly(g,[[-6,0],[48,5],[8,17]],"#b83222"));poly(g,[[-18,-22],[22,-25],[56,-4],[48,5],[-12,12]],"#d9432f");poly(g,[[-10,-20],[-34,-46],[6,-23]],"#f6b93b")});
        dot(g,14,-12,6,"#fffdf5");dot(g,16,-12,3,"#22140d");for(let i=0;i<4;i++)poly(g,[[20+i*8,3],[23+i*8,10],[26+i*8,3]],"#fffdf5");
      });
    }}
});

/* ANT FARM: they carry your open tasks. */
const ant=(g,x,y,a,s,t,load)=>at(g,x,y,a,s,()=>{
  g.strokeStyle="#160b06";g.lineWidth=1;for(let i=-1;i<2;i++){const k=Math.sin(t*16+i*2)*2.4;line(g,[[i*2.6,0],[i*4+k,5.4]],"#160b06");line(g,[[i*2.6,0],[i*4-k,-5.4]],"#160b06")}
  oval(g,-6.4,0,4.6,3.3,"#1d0f08");oval(g,0,0,2.6,2.1,"#2a160c");dot(g,5,0,2.7,"#1d0f08");line(g,[[6,-1],[10,-4]],"#160b06",.8);line(g,[[6,1],[10,4]],"#160b06",.8);
  if(load)at(g,1,-6,.3,1,()=>{oval(g,0,-2,6,3.6,load);line(g,[[-5,-2],[5,-2]],"#0003",.7)});
});
const crumbs=["#8fce5a","#f4c95d","#ef7f6d","#e9e2cf"];
add("ants",{
  back(g,w,h,S){
    g.fillStyle="#3a2618";g.fillRect(0,0,w,h);
    for(let i=0;i<240;i++){g.globalAlpha=.25;oval(g,rnd(i)*w,rnd(i+300)*h,1+rnd(i+1)*3,1+rnd(i+2)*2,i%3?"#2b1a10":"#5a3d27")}g.globalAlpha=1;
    const top=h-S.stage,y=top+S.stage*.36,low=h-15,route=[[-20,y],[w*.1,y+4],[w*.24,low-4],[w*.42,low],[w*.5,y+6],[w*.62,y],[w*.74,low-3],[w*.9,low],[w+20,y+8]];
    const tunnel=(pts,width,c)=>{g.beginPath();pts.forEach(([x,Y],i)=>{if(!i)return g.moveTo(x,Y);const [a,b]=pts[i-1];g.bezierCurveTo((a+x)/2,b,(a+x)/2,Y,x,Y)});g.strokeStyle=c;g.lineWidth=width;g.lineCap="round";g.stroke()};
    const side=[[14,-10],[10,h*.3],[16,h*.6],[w*.1,y+4]],other=[[w-12,-10],[w-16,h*.4],[w-10,h*.7],[w*.9,low]];
    for(const [d,c] of [[23,"#24140b"],[18,"#6d4a2e"]]){tunnel(route,d,c);tunnel(side,d*.72,c);tunnel(other,d*.72,c)}
    for(const [x,Y,r] of [[w*.42,low-6,20],[w*.8,y+4,17]]){oval(g,x,Y,r*1.7,r,"#24140b");oval(g,x,Y,r*1.55,r*.86,"#7d5637")}
    for(let i=0;i<Math.min(24,S.tasks*2+3);i++)dot(g,w*.42-20+(i%8)*5.6,low+5-Math.floor(i/8)*5,3,crumbs[i%4]); // the store
    at(g,w*.8,y+7,0,1.7,()=>{ant(g,0,0,0,1,S.t*.1);poly(g,[[2.6,-2.6],[2.6,-7],[4.2,-4.6],[5.4,-7.6],[6.6,-4.6],[8.2,-7],[8.2,-2.6]],"#f4c95d")});
    const lane=(q,pts)=>{const n=pts.length-1,i=Math.min(n-1,Math.floor(q*n)),k=q*n-i,[a,b]=pts[i],[c,d]=pts[i+1],s=k*k*(3-2*k);return [mix(a,c,k),mix(b,d,s),Math.atan2((d-b)*6*k*(1-k),c-a)]};
    const n=9+Math.min(16,S.alerts*2);
    for(let i=0;i<n;i++){const back=i%2,q=((S.t*(.018+.008*rnd(i))+rnd(i+6))%1),[x,Y,a]=lane(back?1-q:q,route);ant(g,x,Y+(back?4:-3),a+(back?Math.PI:0),.92,S.t+i,!back&&i/2<S.tasks?crumbs[i%4]:"")}
    for(let i=0;i<6;i++){const q=(S.t*.022+rnd(i+40))%1,[x,Y]=lane(q,i%2?side:other),[X,Z]=lane(Math.min(1,q+.02),i%2?side:other);ant(g,x,Y,Math.atan2(Z-Y,X-x),.8,S.t+i,i%3?"":crumbs[i%4])}
  },
  notch(g,W,H,S,box){ // A patrol walks along the lower edge of the notch.
    const half=(S.camera.w||185)/2,span=2*half,n=4+Math.min(4,S.alerts);
    for(let i=0;i<n;i++){const x=(S.t*20+i*span/n)%span;g.globalAlpha=Math.min(1,x/14,(span-x)/14);ant(g,W/2-half+x,S.camera.h+3,0,.78,S.t+i,i%4===1?crumbs[i%3]:"")}
  },
  egg:{word:"picnic",ms:9000,draw(g,W,H,p,S){
    const x=mix(-190,W+190,p),y=H-22,step=Math.abs(Math.sin(p*70))*3;
    for(let i=0;i<13;i++)ant(g,x-96+i*16,y-(i%2)*3,0,1.45,S.t*1.4+i);
    at(g,x,y-14-step,Math.sin(p*36)*.02,1,()=>{
      g.fillStyle="#7b4a2b";g.beginPath();g.roundRect(-92,-52,184,52,8);g.fill();g.fillStyle="#fff1dc";g.beginPath();g.roundRect(-96,-62,192,22,9);g.fill();for(let i=0;i<8;i++)oval(g,-80+i*23,-40,8,6+rnd(i)*9,"#fff1dc");
      g.fillStyle="#f59bb0";g.fillRect(-92,-27,184,6);for(let i=0;i<3;i++){const c=-44+i*44;g.fillStyle="#7fc4d6";g.fillRect(c-3,-86,6,25);oval(g,c,-93,3.4,6+Math.sin(p*90+i)*1.6,"#ffc53d")}dot(g,68,-68,8,"#d9342b");
    });
    const sign=x-168;ant(g,sign,y,0,1.45,S.t);line(g,[[sign,y-6],[sign,y-50]],"#caa273",3);at(g,sign,y-66,Math.sin(p*36)*.08,1,()=>{g.fillStyle="#f6ead0";g.fillRect(-46,-17,92,34);words(g,"UNION BREAK",0,1,"15px Patrick","#3a2114")});
    if(p>.35&&p<.75)words(g,"“Act natural.”",x+112,y-40,"18px Patrick","#fff1dc","left");
  }}
});

/* CAT: it lives on your page and has opinions. */
const catInk="#1b1622";
function cat(g,x,y,s,S,mood){ // mood: "sleep", "sit" or "walk"
  at(g,x,y,0,s,()=>{
    const breath=Math.sin(S.t*1.7)*1.4,fur="#e39a4f",dark="#c07832",cream="#fbe9d0";
    g.lineCap="round";g.strokeStyle=fur;g.lineWidth=10;g.beginPath();g.moveTo(-40,-9);
    const tail=Math.sin(S.t*(mood==="sleep"?.7:2.2))*13;g.bezierCurveTo(-66,-8,-74,-34+tail*.4,-60+tail*.5,-46-tail*.6);g.stroke();
    if(mood==="walk")for(let i=0;i<4;i++){const a=Math.sin(S.t*9+i*1.7)*.5;at(g,-28+i*19,-14,a,1,()=>{g.fillStyle=i%2?fur:dark;g.beginPath();g.roundRect(-5,0,10,20,5);g.fill()})}
    oval(g,0,-22-breath*.4,mood==="sleep"?46:43,(mood==="sleep"?20:23)+breath,fur);
    for(let i=0;i<4;i++)line(g,[[-26+i*13,-43-breath+Math.abs(i-1.5)*2],[-23+i*13,-31]],dark,4);
    const hx=mood==="sleep"?31:35,hy=mood==="sleep"?-17:-46-breath*.3,a=Math.atan2(S.py-(y+hy*s),S.px-(x+hx*s)),d=2.6;
    for(const e of [-1,1]){poly(g,[[hx+e*19,hy-6],[hx+e*15,hy-28],[hx+e*3,hy-15]],fur);poly(g,[[hx+e*16,hy-10],[hx+e*14,hy-21],[hx+e*7,hy-14]],"#f3a7a0")}
    oval(g,hx,hy,21,17,fur);oval(g,hx,hy+7,11,7,cream);line(g,[[hx,hy-16],[hx,hy-9]],dark,3);
    for(const e of [-1,1]){
      if(mood==="sleep"){g.beginPath();g.arc(hx+e*8,hy-2,4,.2,Math.PI-.2);g.strokeStyle=catInk;g.lineWidth=1.8;g.stroke()}
      else{oval(g,hx+e*8,hy-3,5,S.t%4.7<.12?.6:5.4,"#d8f28c");oval(g,hx+e*8+Math.cos(a)*d*.6,hy-3+Math.sin(a)*d*.7,1.7,3.9,catInk)}
      line(g,[[hx+e*10,hy+6],[hx+e*25,hy+3]],"#fff9",1);line(g,[[hx+e*10,hy+8],[hx+e*24,hy+10]],"#fff9",1);
    }
    poly(g,[[hx-2.5,hy+3],[hx+2.5,hy+3],[hx,hy+6]],"#d8646a");
    if(mood==="sleep")for(let i=0;i<3;i++){const q=(S.t*.3+i/3)%1;g.globalAlpha=Math.sin(q*Math.PI)*.9;words(g,"z",hx+20+q*20,hy-20-q*32,(10+q*9)+"px Fredoka","#fff3da")}
    else if(mood==="sit")for(const e of [18,31])oval(g,e,-3,8,5,cream);
  });
}
const mouse=(g,x,y,dir,t)=>at(g,x,y,0,[dir,1],()=>{g.beginPath();g.moveTo(-9,-3);g.quadraticCurveTo(-18,-10+Math.sin(t*9)*3,-24,-3);g.strokeStyle="#d9a3a8";g.lineWidth=1.5;g.stroke();oval(g,0,-5,10,6,"#a9a3b8");dot(g,5,-11,4,"#c8c2d6");dot(g,8,-6,1.2,"#111");dot(g,11,-4,1.3,"#e98a92")});
add("cat",{
  back(g,w,h,S){
    g.fillStyle=fade(g,0,0,0,h,"#2b2440","#3a2b46");g.fillRect(0,0,w,h);
    g.globalAlpha=.09;for(let y=20;y<h;y+=44)for(let x=(y/44%2)*30+10;x<w;x+=60){oval(g,x,y,5,4,"#ffd9a0");for(let i=-1;i<2;i++)dot(g,x+i*5,y-6-(i?0:1.5),1.9)}
    g.globalAlpha=1;const floor=h-12,bed=w*.72;g.fillStyle="#1e1830";g.fillRect(0,floor,w,20);g.fillStyle="#6a4a5c";g.fillRect(0,floor-1,w,2);
    oval(g,bed,floor+1,72,12,"#b2476a");oval(g,bed,floor-3,60,8,"#d96a86");
    at(g,w*.16,floor-S.stage*.42,0,1,()=>{const r=Math.min(19,S.stage*.3);g.fillStyle="#141b38";g.fillRect(-r*1.5,-r*1.2,r*3,r*2.3);dot(g,r*.5,-r*.3,r*.42,"#ffe6ad");g.strokeStyle="#8b6478";g.lineWidth=3;g.strokeRect(-r*1.5,-r*1.2,r*3,r*2.3);line(g,[[0,-r*1.2],[0,r*1.1]],"#8b6478",2)});
    dot(g,w*.34,floor-10,10,"#58b8a8");for(let i=0;i<4;i++){g.beginPath();g.arc(w*.34,floor-10,10-i*2.4,i+.4,i+3);g.strokeStyle="#d5fff2aa";g.lineWidth=1;g.stroke()}
    for(let i=0;i<Math.min(6,S.alerts);i++){const q=(S.t*(.05+.02*rnd(i))+rnd(i+3))%1,back=q>.5;mouse(g,mix(w*.02,w*.58,back?2-2*q:2*q),floor+1,back?-1:1,S.t+i)}
    cat(g,bed-4,floor-4,Math.min(1,S.stage/72)*.95,S,S.idle>7&&S.page!=="thumb"?"sleep":"sit");
  },
  notch(g,W,H,S,box){ // Two paws hang from the notch and swat at a near pointer.
    if(!box)return;
    const top=S.camera.h-2,near=S.py<top+90&&Math.abs(S.px-W/2)<120;
    for(const e of [-1,1]){const x=W/2+e*17,reach=near&&(S.px-W/2)*e>-8?14+Math.sin(S.t*15)*8:5+Math.sin(S.t*1.4+e)*1.5,lean=near?clamp((S.px-x)/90,-1,1)*13:0;
      g.strokeStyle="#e39a4f";g.lineWidth=11;g.lineCap="round";line(g,[[x,top-6],[x+lean,top+reach]],"#e39a4f",11);oval(g,x+lean,top+reach+2,7.5,6,"#fbe9d0");for(let i=-1;i<2;i++)line(g,[[x+lean+i*3.4,top+reach+3],[x+lean+i*3.4,top+reach+7]],"#c07832",1)}
  },
  egg:{word:"meow",ms:7200,
    draw(g,W,H,p,S,box){
      const edge=box?box.x+box.w:W*.8,go=p<.24?mix(W+90,edge+62,p/.24):p<.72?edge+62:mix(edge+62,W+120,(p-.72)/.28),y=Math.min(H-6,(data.dock?.h||38)+118),x=Math.min(go,W-20+(p<.24||p>.72?200:0));
      const hit=[.31,.43,.56].some(v=>Math.abs(p-v)<.022);
      at(g,x,y,0,[p>.72?1:-1,1],()=>cat(g,0,0,1.25,{...S,px:-999,py:0},p<.24||p>.72?"walk":"sit"));
      if(p>=.24&&p<=.72)line(g,[[x-28,y-14],[hit?edge-8:edge+22,y-(hit?28:16)]],"#e39a4f",13),dot(g,hit?edge-8:edge+22,y-(hit?28:16),9,"#fbe9d0");
      const say=p<.3?"":p<.42?"…":p<.55?"…!":p<.72?"It was like that.":"";if(say)words(g,say,Math.min(x-10,W-70),y-108,"600 17px Fredoka","#fff3da");
    }}
});

/* LAVA LAMP: the volume is the heat. */
const lavaLow=document.createElement("canvas");
function lava(g,w,h,t,heat,n,hue=0){
  const k=8,W=lavaLow.width=Math.max(8,Math.ceil(w/k)),H=lavaLow.height=Math.max(8,Math.ceil(h/k)),c=lavaLow.getContext("2d"),im=c.createImageData(W,H),b=[];
  for(let i=0;i<n;i++){const v=(.05+.11*heat)*(.6+rnd(i)*.8),q=(t*v+rnd(i+9))%2,y=q<1?q:2-q,e=y*y*(3-2*y);b.push([W*(.06+.88*rnd(i+20))+Math.sin(t*.3+i*2)*W*.035,H*(1.06-e*1.1),(Math.min(W,H*1.4)*(.035+.065*rnd(i+31)))**2])}
  for(let y=0,p=0;y<H;y++)for(let x=0;x<W;x++,p+=4){
    let f=H*.9/((H+3-y)**1.72+2);for(const [X,Y,r] of b)f+=r/((x-X)**2+(y-Y)**2+1);
    const a=clamp((f-.82)*4),q=y/H,m=clamp((f-1)*.35);im.data[p]=255;im.data[p+1]=mix(170,44,q)+m*60;im.data[p+2]=mix(60,130,q);im.data[p+3]=a*255;
  }
  c.putImageData(im,0,0);g.save();if(hue)g.filter="hue-rotate("+hue+"deg)";g.imageSmoothingEnabled=true;g.imageSmoothingQuality="high";g.drawImage(lavaLow,0,0,w,h);g.restore();
}
add("lava",{
  back(g,w,h,S){
    g.fillStyle=fade(g,0,0,0,h,"#2a0f45","#4a1253","#7a1c4e");g.fillRect(0,0,w,h);
    lava(g,w,h,S.t+40,.3+S.volume,9+Math.min(8,S.alerts));
    const veil=g.createLinearGradient(0,0,0,h);veil.addColorStop(0,"#2f1049c8");veil.addColorStop(clamp(1-S.stage*1.5/h),"#2f1049a0");veil.addColorStop(clamp(1-S.stage*.8/h),"#2f104900");g.fillStyle=veil;g.fillRect(0,0,w,h);
    g.fillStyle=fade(g,0,0,w,0,"#ffffff14","#ffffff00","#ffffff00","#0000002e");g.fillRect(0,0,w,h);
  },
  notch(g,W,H,S,box){ // One drop hangs from the notch until it lets go.
    if(!box)return;
    const top=S.camera.h-1,q=(S.t%7)/7,len=q<.6?ease(q/.6)*20:20-ease((q-.6)/.1)*20,x=W/2;
    g.fillStyle="#ff7a4a";g.beginPath();g.moveTo(x-30,top);g.bezierCurveTo(x-10,top,x-8,top+len*.5,x-6,top+len);g.arc(x,top+len,6,Math.PI,0,true);g.bezierCurveTo(x+8,top+len*.5,x+10,top,x+30,top);g.fill();
    if(q>.6&&q<.85){g.globalAlpha=1-(q-.6)*4;dot(g,x,top+20+(q-.6)*90,6-(q-.6)*8,"#ff7a4a")}
  },
  egg:{word:"groovy",ms:8200,
    draw(g,W,H,p,S){
      const k=Math.min(1,p*7,(1-p)*7),y=S.camera.h+30*k,x=W/2;
      for(let i=0;i<16;i++){const a=i*TAU/16+p*4;g.globalAlpha=.16*k;poly(g,[[x,y],[x+Math.cos(a)*W,y+Math.sin(a)*W],[x+Math.cos(a+.16)*W,y+Math.sin(a+.16)*W]],"hsl("+(i*47+p*900)%360+" 95% 62%)")}
      g.globalAlpha=k;line(g,[[x,0],[x,y-20]],"#ddd",1.5);dot(g,x,y,22,"#8f93a8");
      for(let i=-4;i<=4;i++)for(let j=-4;j<=4;j++)if(i*i+j*j<17){g.fillStyle="hsl("+((i*40+j*70+p*1400)%360)+" 60% "+(52+34*rnd(i*9+j+Math.floor(p*60)))+"%)";g.fillRect(x+i*4.7-2,y+j*4.7-2,4,4)}
      for(let i=0;i<40;i++){g.globalAlpha=k*.5;const a=rnd(i)*TAU+p*3,r=(.2+rnd(i+4))*W*.5;oval(g,x+Math.cos(a)*r,y+Math.abs(Math.sin(a))*r*.8,6,3.6,"hsl("+(i*50)%360+" 90% 75%)",a)}
    }}
});

/* HAUNTED HOUSE: a lit window for every alert. */
const ghost=(g,x,y,s,t,face=0)=>at(g,x,y,Math.sin(t)*.06,s,()=>{
  g.fillStyle="#f1f4ff";g.beginPath();g.moveTo(-17,18);g.bezierCurveTo(-21,-32,21,-32,17,18);for(let i=0;i<4;i++)g.quadraticCurveTo(17-i*8.5-4,18+(i%2?-7:7)+Math.sin(t*4+i)*2.4,17-(i+1)*8.5,18);g.fill();
  oval(g,-6,-6,2.6,face?5:3.8,"#1a1230");oval(g,6,-6,2.6,face?5:3.8,"#1a1230");oval(g,0,5,face?6:2.2,face?8:2.6,"#1a1230");
});
const bat=(g,x,y,s,t)=>at(g,x,y,0,s,()=>{const f=Math.sin(t*13)*6;g.fillStyle="#0c0716";g.beginPath();g.moveTo(0,0);g.quadraticCurveTo(-7,-9-f,-17,-2-f);g.quadraticCurveTo(-11,0,-9,4);g.quadraticCurveTo(-5,1,0,6);g.quadraticCurveTo(5,1,9,4);g.quadraticCurveTo(11,0,17,-2-f);g.quadraticCurveTo(7,-9-f,0,0);g.fill()});
add("haunted",{
  back(g,w,h,S){
    g.fillStyle=fade(g,0,0,0,h,"#120b20","#24133b","#43215a");g.fillRect(0,0,w,h);
    const base=h-9,mx=w*.8,my=h-S.stage*.8;glow(g,mx,my,S.stage*2,"#ffd98a44","#ffd98a00");dot(g,mx,my,S.stage*.36,"#ffe3a3");dot(g,mx-7,my-4,4,"#eec983");dot(g,mx+6,my+7,3,"#eec983");
    hills(g,w,base-3,S.stage*.4,2.2,"#1b0f2c",h);
    const k=S.stage/72,x=w*.47,win=[];g.fillStyle="#0b0614";
    const wall=(a,b,c,d)=>g.fillRect(x+a*k,base+b*k,c*k,d*k),roof=(...p)=>poly(g,p.map(([a,b])=>[x+a*k,base+b*k]),"#0b0614");
    wall(-46,-36,92,40);roof([-54,-35],[-20,-56],[12,-56],[50,-35]);wall(18,-62,24,64);roof([12,-61],[30,-86],[48,-61]);wall(-40,-52,18,24);roof([-45,-50],[-31,-70],[-17,-50]);wall(-8,-64,7,12);
    for(const c of [[-38,-27],[-24,-27],[8,-27],[34,-27],[26,-50],[-35,-45],[-10,-46],[26,-32]])win.push(c);
    win.forEach(([a,b],i)=>{const lit=i<S.alerts,f=lit&&rnd(i+Math.floor(S.t*7))>.94;g.fillStyle=lit&&!f?"#ffc94d":"#2a1b3f";if(lit&&!f){g.shadowColor="#ffb52e";g.shadowBlur=9}g.beginPath();g.roundRect(x+a*k,base+b*k,8*k,11*k,[4*k,4*k,0,0]);g.fill();g.shadowBlur=0;
      if(!lit&&(S.t*.4+i*1.7)%6<1.1){dot(g,x+(a+2.6)*k,base+(b+5)*k,.9,"#ff6a4d");dot(g,x+(a+5.6)*k,base+(b+5)*k,.9,"#ff6a4d")}});
    g.fillStyle="#3a2150";g.beginPath();g.roundRect(x-8*k,base-15*k,12*k,18*k,[6*k,6*k,0,0]);g.fill();
    for(const [tx,s] of [[w*.12,1],[w*.27,.7],[w*.93,.85]]){line(g,[[tx,base+4],[tx,base-32*s*k],[tx-11*s,base-48*s*k]],"#0b0614",4*s);line(g,[[tx,base-28*s*k],[tx+13*s,base-44*s*k],[tx+10*s,base-55*s*k]],"#0b0614",2.6*s);line(g,[[tx,base-16*s*k],[tx-12*s,base-26*s*k]],"#0b0614",2.2*s)}
    for(let i=0;i<5;i++){const q=(S.t*(.03+.015*i)+rnd(i))%1;bat(g,mix(w+30,-30,q),h-S.stage*(.62+.36*rnd(i+3))+Math.sin(q*22+i)*9,.55+rnd(i+8)*.35,S.t+i)}
    if(S.night){const q=(S.t*.026)%1;g.globalAlpha=.55*Math.sin(q*Math.PI);ghost(g,mix(w*.02,w*.98,q),base-S.stage*.4+Math.sin(S.t)*6,.82,S.t);g.globalAlpha=1}
    for(let i=0;i<5;i++){g.globalAlpha=.1;oval(g,((i*w*.27+S.t*9*(i%2?1:.6))%(w+300))-150,h-4,150,13,"#c9b6ff")}
  },
  notch(g,W,H,S,box){ // A spider lives under the notch. It does not like visitors.
    if(!box)return;const top=S.camera.h,x=W/2+S.camera.w*.3,near=Math.hypot(S.px-x,S.py-top-34)<75,y=top+(near?7:30+Math.sin(S.t*.9)*11);
    line(g,[[x,top-4],[x,y]],"#ffffff88",.8);oval(g,x,y+5,5.6,6.6,"#d9c8ff");oval(g,x,y+5,4.6,5.6,"#5a3f8c");dot(g,x,y-1,3.6,"#8a6fc0");for(const e of [-1,1])for(let i=0;i<4;i++)line(g,[[x,y+2],[x+e*(8+i),y-5+i*4+Math.sin(S.t*6+i)],[x+e*(10-i*.6),y+3+i*4]],"#8a6fc0",1.2);dot(g,x-1.5,y-1.6,1.1,"#ff6a4d");dot(g,x+1.5,y-1.6,1.1,"#ff6a4d");
  },
  egg:{word:"boo",ms:6400,
    draw(g,W,H,p,S,box){
      const b=box||{x:0,y:0,w:W,h:H},k=Math.min(1,p*9,(1-p)*9);g.save();g.beginPath();g.roundRect(b.x,b.y,b.w,b.h,16);g.clip();g.globalAlpha=k*.95;g.fillStyle="#07040d";g.fillRect(b.x,b.y,b.w,b.h);g.globalAlpha=1;
      if(p<.52)for(let i=0;i<14;i++){if(p<.08+i*.026)continue;const x=b.x+30+rnd(i)*(b.w-60),y=b.y+24+rnd(i+9)*(b.h-48),s=S.t*2+i;for(const e of [-7,7])oval(g,x+e,y,4,s%3<.2?.5:5,"#fff0a8"),oval(g,x+e+Math.sin(p*20)*1.6,y,1.3,3,"#07040d")}
      g.restore();
      if(p>.5&&p<.8){const q=clamp((p-.5)/.05);g.globalAlpha=k;ghost(g,W/2,H*.5+18,mix(.4,Math.min(9,H/52),ease(q)),S.t*3,1);words(g,"BOO!",W/2,H*.5+H*.27,Math.round(Math.min(66,H*.18))+"px Creepster","#4b2b73")}
      if(p>=.8){g.globalAlpha=k;ghost(g,W/2,H*.5-6,1.6,S.t);words(g,"sorry. was that too much?",W/2,H*.5+50,"15px Sans","#e8e2ff")}
    }}
});

/* SNOW GLOBE: quick movement stirs the snow. */
const pine=(g,x,y,s)=>at(g,x,y,0,s,()=>{g.fillStyle="#4d3528";g.fillRect(-2.5,-6,5,8);for(let i=0;i<3;i++){poly(g,[[-15+i*3.4,-5-i*10],[0,-24-i*10],[15-i*3.4,-5-i*10]],"#1e5a54");poly(g,[[-7+i*1.6,-15-i*10],[0,-24-i*10],[7-i*1.6,-15-i*10],[2,-17-i*10],[-2,-14-i*10]],"#eaf5ff")}});
const snowman=(g,x,y,s,t,wave=0)=>at(g,x,y,0,s,()=>{dot(g,0,-9,11,"#f4faff");dot(g,0,-26,8,"#fff");at(g,8,-20,-.6+Math.sin(t*8)*wave,1,()=>line(g,[[0,0],[13,-2],[17,-6]],"#6b4630",1.8));line(g,[[-8,-13],[-19,-19]],"#6b4630",1.8);dot(g,-3,-28,1.2,"#111");dot(g,3,-28,1.2,"#111");poly(g,[[0,-26],[9,-24],[0,-23.6]],"#ff8a3c");g.fillStyle="#d4465a";g.fillRect(-8,-20,16,3.6);g.fillRect(3,-19,4,10);g.fillStyle="#1d2338";g.fillRect(-9,-34,18,3);g.fillRect(-6,-44,12,11)});
let stir=0,stirred=0;
add("globe",{
  back(g,w,h,S){
    if(S.t!==stirred){stir=Math.max(S.speed,stir*.985);stirred=S.t}const e=S.page==="thumb"?.3:stir;
    g.fillStyle=S.night?fade(g,0,0,0,h,"#0f1c3a","#1c3560","#3a5f8f"):fade(g,0,0,0,h,"#1d4470","#285a8a","#3a739f","#a4cbe0");g.fillRect(0,0,w,h);
    const base=h-10,k=S.stage/72;hills(g,w,base-S.stage*.18,S.stage*.55,1.1,"#7fa3c4",h);hills(g,w,base-S.stage*.03,S.stage*.4,3.6,"#b6d0e4",h);
    for(let i=0;i<9;i++)pine(g,w*(.04+.115*i)+rnd(i)*20,base-4-rnd(i+2)*8,(.7+rnd(i+3)*.55)*k);
    g.fillStyle="#eef7ff";g.beginPath();g.moveTo(0,h);for(let x=0;x<=w+10;x+=10)g.lineTo(x,base-3-4*Math.sin(x*.013+1));g.lineTo(w,h);g.fill();
    for(let i=0;i<3;i++){const x=w*(.3+.18*i),y=base-2,on=S.night;at(g,x,y,0,k,()=>{g.fillStyle=["#a8483e","#3e6a8f","#a87c3e"][i];g.fillRect(-15,-20,30,22);poly(g,[[-20,-19],[0,-36],[20,-19]],"#f3faff");if(on){g.shadowColor="#ffc55a";g.shadowBlur=8}g.fillStyle=on?"#ffd76e":"#dceaf5";g.fillRect(-10,-14,7,7);g.fillRect(3,-14,7,7);g.shadowBlur=0;for(let j=0;j<3;j++){const q=(S.t*.25+j/3+i*.2)%1;g.globalAlpha=.4*(1-q);dot(g,9+Math.sin(q*5+i)*4,-34-q*22,2+q*4,"#fff")}g.globalAlpha=1})}
    snowman(g,w*.17,base,k,S.t,S.alerts?.5:0);if(S.alerts)words(g,S.alerts+" new",w*.17+34*k,base-46*k,"600 "+Math.round(11*k+1)+"px Sans","#fff");
    const code=S.weather,falls=code>=71&&code<=86?1:code>=51?.7:.42,n=Math.round(90*falls+160*e);
    for(let i=0;i<n;i++){const v=16+rnd(i)*24,a=e*(rnd(i+5)*9+S.t*3),y=(rnd(i+60)*h+S.t*v+Math.sin(a)*e*90+h)%h,x=(rnd(i+30)*w+Math.sin(S.t*.7+i)*12+Math.cos(a)*e*120+w*2)%w;g.globalAlpha=.4+.5*rnd(i+2);dot(g,x,y,.8+rnd(i+7)*1.8,"#fff")}
    g.globalAlpha=.1;g.beginPath();g.ellipse(w*.22,h*.2,w*.24,h*.13,-.5,0,TAU);g.fillStyle="#fff";g.fill();
  },
  egg:{word:"shake",ms:7000,start(){stir=1},
    draw(g,W,H,p,S){
      const k=Math.min(1,p*6,(1-p)*4);for(let i=0;i<260;i++){const q=(p*(1.6+rnd(i))+rnd(i+4))%1,y=q*H;if(y<S.camera.h)continue;g.globalAlpha=k*.9;dot(g,(rnd(i+9)*W+Math.sin(p*20+i)*60+p*260)%W,y,1+rnd(i+1)*2.6,"#fff")}
      const x=mix(-60,W+60,clamp((p-.18)/.8));g.globalAlpha=1;at(g,x,H-14,Math.sin(p*60)*.22,1.7,()=>snowman(g,0,0,1,S.t,.9));if(p>.35&&p<.7)words(g,"Again! Again!",x+20,H-104,"19px Berkshire","#fff");
    }}
});

/* PIXEL QUEST: your day as a very small role-playing game. */
const px=(g,rows,x,y,s,map,flip)=>rows.forEach((r,j)=>[...r].forEach((c,i)=>{if(c!=="."){g.fillStyle=map[c];g.fillRect(Math.round(x+(flip?r.length-1-i:i)*s),Math.round(y+j*s),s+.3,s+.3)}}));
const hero=[["..hhhh..",".hhhhhh.",".hfkfk..",".hffff..","..rrrr.s",".rrrrrfs","..rrrr.s","..b..b..",".bb..bb."],["..hhhh..",".hhhhhh.",".hfkfk..",".hffff..","..rrrr.s",".rrrrrfs","..rrrr.s","...bb...","...bbb.."]];
const slime=["..gggg..",".gggggg.","ggwggwgg","ggkggkgg","gggggggg","gggggggg"],heart=[".rr.rr.","rwrrrrr","rrrrrrr",".rrrrr.","..rrr..","...r..."],coin=[".yy.","yywy","yyyy",".yy."];
const inks={h:"#6b3f22",f:"#ffd2a1",k:"#1b1430",r:"#e5484d",b:"#3a4a9f",s:"#dfe7f5",g:"#5fd35b",w:"#ffffff",y:"#ffcf3f",p:"#a45be0",o:"#ff8a3c"};
add("quest",{
  back(g,w,h,S){
    const n=S.night,s=2,floor=h-16;g.fillStyle=n?"#1a1a3f":"#28489c";g.fillRect(0,0,w,h);
    const band=(y,c)=>{g.fillStyle=c;g.fillRect(0,y,w,h)};band(h-S.stage*1.28,n?"#232358":"#3a68c4");band(h-S.stage*1.14,n?"#2a2a64":"#5b93e6");band(h-S.stage,n?"#30306f":"#8fc3f7");
    if(n)for(let i=0;i<40;i++){g.globalAlpha=rnd(i+Math.floor(S.t*2))>.3?.8:.2;g.fillStyle="#fff";g.fillRect(Math.floor(rnd(i)*w/2)*2,Math.floor(rnd(i+5)*(h-60)/2)*2,2,2)}g.globalAlpha=1;
    const step=(speed,hgt,c,seed)=>{g.fillStyle=c;for(let x=-(S.t*speed%8);x<w;x+=8){const i=Math.floor((x+S.t*speed)/8+.5),y=Math.round((Math.sin(i*.14+seed)+Math.sin(i*.31+seed))*hgt/4/4)*4;g.fillRect(Math.round(x),floor-hgt/2-y,9,h)}};
    step(3,S.stage*.75,n?"#2b3a78":"#5fae7a",1);step(7,S.stage*.4,n?"#234c5e":"#3f9460",4);
    g.fillStyle="#7a4a2c";g.fillRect(0,floor,w,16);g.fillStyle="#4fb04a";g.fillRect(0,floor,w,5);const run=S.t*34;
    for(let x=-(run%24);x<w;x+=24){g.fillStyle="#5c3520";g.fillRect(x,floor+9,8,3);g.fillStyle="#7fd86a";g.fillRect(x+4,floor-3,2,3);g.fillRect(x+9,floor-2,2,2)}
    const hx=w*.3,foes=Math.min(7,S.alerts);let jump=0;
    for(let i=0;i<foes;i++){const x=w+40-((run*1.25+i*(w+80)/Math.max(1,foes))%(w+80)),d=x-hx;if(d>-26&&d<52)jump=Math.max(jump,Math.sin((d+26)/78*Math.PI));px(g,slime,x,floor-6*3+(Math.floor(S.t*4+i)%2),3,{...inks,g:["#5fd35b","#5bb7ff","#ff7ac0"][i%3]})}
    for(let i=0;i<Math.min(6,Math.max(1,S.tasks));i++){const x=w+30-((run+i*76+130)%(w+60));if(x>hx+16)px(g,coin,x,floor-46+Math.round(Math.sin(S.t*3+i)*2)*2,3,inks)}
    px(g,hero[Math.floor(S.t*7)%2],hx,floor-27-Math.round(jump*S.stage*.4/3)*3,3,inks);
    const hearts=Math.ceil(S.battery*5);for(let i=0;i<5;i++)px(g,heart,w-26-(4-i)*18,h-S.stage+4,2,i<hearts?inks:{r:"#0004",w:"#0004"});
    if(S.page!=="thumb"){words(g,"LV "+(1+Math.floor(S.hour)),14,h-S.stage+11,"8px PressStart","#fff","left");if(S.soon!=null){if(Math.floor(S.t*2)%2)words(g,"BOSS IN "+S.soon+"!",w/2,h-S.stage+11,"8px PressStart","#ffcf3f")}}
  },
  egg:{word:"level up",ms:7600,
    draw(g,W,H,p,S){
      const beast=["..p......p....","..pp....pp....","..pppppppp....",".pwkpppwkpp...",".pppppppppppo.","pppppppppppppo",".ppwpwpwppppo.","..ppppppppp...",".pppppppppppp.","ppyyyyppp.ppp.","ppyyyyppp..pp.",".pyyyypp....p.",".ppp.ppp......"];
      const s=Math.max(4,Math.floor(H/52)),bx=mix(W+20,W*.62,ease(p*5)),by=H-13*s-10+(Math.floor(p*40)%2)*3,dead=p>.45,hx=p<.3?mix(-60,W*.24,ease(p/.3)):p<.45?mix(W*.24,W*.56,ease((p-.3)/.15)):mix(W*.56,W*.4,ease((p-.45)/.1));
      if(!dead||Math.floor(p*90)%2&&p<.55){px(g,beast,bx,by,s,dead?{p:"#fff",w:"#fff",k:"#fff",y:"#fff",o:"#fff"}:inks);if(!dead){g.fillStyle="#1b1430";g.fillRect(W/2-124,S.camera.h+12,248,14);g.fillStyle="#e5484d";g.fillRect(W/2-121,S.camera.h+15,242*clamp((.45-p)/.25),8);words(g,"MONDAY",W/2,S.camera.h+38,"10px PressStart","#fff")}}
      px(g,hero[Math.floor(p*50)%2],hx,H-9*s*1.2-10-(p>.3&&p<.45?Math.sin((p-.3)/.15*Math.PI)*H*.3:0),s*1.2,inks);
      if(dead)for(let i=0;i<40;i++){const q=clamp((p-.45)/.4);g.globalAlpha=1-q;g.fillStyle=["#ffcf3f","#fff","#ff8a3c"][i%3];g.fillRect(bx+6*s+Math.cos(i)*q*W*.4*rnd(i),by+6*s+Math.sin(i)*q*H*.6*rnd(i+3)+q*q*80,6,6)}
      if(p>.55){g.globalAlpha=Math.min(1,(1-p)*8);g.fillStyle="#1b1430f2";g.fillRect(W/2-165,H/2-48,330,96);g.strokeStyle="#fff";g.lineWidth=3;g.strokeRect(W/2-160,H/2-43,320,86);words(g,"LEVEL UP!",W/2,H/2-18,"20px PressStart","#ffcf3f");words(g,"+1 patience   +2 coffee",W/2,H/2+18,"16px DotGothic","#fff")}
    }}
});
}
