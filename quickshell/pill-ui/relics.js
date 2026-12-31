// The pages of the object themes: a slab of the object's own stuff, lit by the
// same lamps, and one big cut across the page for the secret word.
{
const slab=document.createElement("canvas"),blade=document.createElement("canvas");
const page=id=>({swordsman:"dragonslayer",breath:"nichirin",horizon:"blackhole"})[id]||id;
const state=S=>({battery:S.battery*100,alerts:S.alerts,near:S.soon==null?0:(11-S.soon)/11});
const words={lightblade:"force",racer:"box box",koobideh:"sumac",slinger:"responsibility",ink:"we",blast:"power level",katana:"lightning"};
for(const id of Object.keys(objectLooks)){
  const old=Scenes.all[id];
  Scenes.add(id,{
    back(g,w,h,S){
      const thumb=S.page==="thumb",k=thumb?.52:1;
      if(!Forge.draw(slab,{kind:"page",id:page(id),w,h,unit:thumb?1:1,dpr:(devicePixelRatio||1)*k,reach:[thumb?1:Math.max(3,parseFloat(getComputedStyle(root).borderTopLeftRadius)||0),0],t:S.t,hour:thumb?new Date().getHours():S.hour,state:state(S)}))return;
      g.drawImage(slab,0,0,w,h);
      if(thumb||id!=="horizon")hero(g,id,w,h,S,thumb); // The black hole is its own close view.
    },
    egg:old?.egg||{word:words[id],ms:1500,draw(g,W,H,p,S){ // The object itself crosses the page.
      const z=H/62,q=p<.2?0:p<.42?(p-.2)/.22:1,flash=Math.max(0,1-Math.abs(p-.44)*16);
      if(p>.2&&p<.9&&bigObject(id,z,S)){const len=blade.width/blade.height*37*z;g.globalAlpha=p>.6?1-(p-.6)/.3:1;g.save();g.translate(W/2,H/2);g.rotate(-.09);g.drawImage(blade,-W*1.5+(1-(1-q)**3)*W*1.5-len/2,-18.5*z,len,37*z);g.restore()}
      g.globalAlpha=flash*.8;g.fillStyle="#fff";g.fillRect(0,0,W,H);
    }}
  });
}
function bigObject(id,z,S,again){
  const bar=objectLooks[id],R=bars[bar].closed[0];
  return forgeArt(bar,{on:blade,w:(2*R+185)*z,h:37*z,unit:z,dpr:Math.min(2,devicePixelRatio||1),reach:[R,R],t:S.t,state:{...state(S),alerts:3},again});
}
// A close view of the object at the foot of the page, out of focus towards the text.
function hero(g,id,w,h,S,thumb){
  const bar=objectLooks[id],R=bars[bar].closed[0],z=thumb?w/(2*R+185)*1.02:Math.max(2.1,w/300);
  if(!bigObject(id,z,S,thumb?thumbsLater:()=>Scenes.draw()))return;
  const W=(2*R+185)*z,H=37*z;
  g.save();
  if(thumb){const mid=h*(w>h*2.6?.3:.42);g.shadowColor="#000c";g.shadowBlur=14;g.shadowOffsetY=6;g.drawImage(blade,w/2-W/2,mid-H/2,W,H);
    if(HOST.camera===false){g.restore();return}
    const x=w/2-92.5*z;g.shadowBlur=0;g.shadowOffsetY=0;g.fillStyle="#000";g.beginPath();g.roundRect(x,mid-H/2,185*z,H,[0,0,11*z,11*z]);g.fill()}
  else{g.translate(w*.5,h);g.rotate(-.05);g.shadowColor="#000";g.shadowBlur=40;g.drawImage(blade,["blast","lightblade"].includes(id)?-w*.52:-W+w*.56,-H*.92,W,H);g.setTransform(1,0,0,1,0,0);
    const d=devicePixelRatio||1;g.fillStyle="#0003";g.fillRect(0,0,w*d,h*d)}
  g.restore();
}
}
