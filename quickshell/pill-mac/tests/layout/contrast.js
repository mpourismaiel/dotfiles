// Can the words be read on the drawn materials? Opens the object themes and compares every label with the pixels behind it: 90% of them must
// give 4.5:1. Counts the shade behind bar keys, plates, see-through text and the
// fade at the foot of a list. Also checks that what hangs under the notch is in its middle. Keys filled with a gradient are not measured.
const LEAST=4.5,out=(...a)=>console.log(a.join(" "));
const light=(r,g,b)=>{const f=x=>(x/=255)<=.03928?x/12.92:((x+.055)/1.055)**2.4;return .2126*f(r)+.7152*f(g)+.0722*f(b)};
const pen=(w,h)=>{const c=document.createElement("canvas");c.width=w;c.height=h;return c.getContext("2d",{willReadFrequently:true})};
const dot=pen(1,1),rgba=c=>{dot.clearRect(0,0,1,1);dot.fillStyle=c;dot.fillRect(0,0,1,1);return dot.getImageData(0,0,1,1).data};
const FADE=24; // The mask on a long list, in bars.css.

// The contrast of one label where it now is, or null when it cannot be seen there.
function ratio(win,el){
  const d=win.document,css=(e,p)=>win.getComputedStyle(e,p),range=d.createRange();range.selectNodeContents(el);
  const hint=el.placeholder?css(el,"::placeholder"):null;
  let {left,top,right,bottom}=(hint?el:range).getBoundingClientRect(),fade=1;
  const chain=[];for(let e=el;e&&e.tagName!=="MAIN"&&e!==d.body;e=e.parentElement)chain.unshift(e);
  for(const e of chain){
    const s=css(e),r=e.getBoundingClientRect();if(s.visibility==="hidden"||+s.opacity===0)return null; // Shown only under the pointer.
    if(e.tagName==="SECTION"&&s.maskImage!=="none")fade=Math.min(1,Math.max(0,(r.bottom-bottom)/FADE));
    if(s.overflowX!=="visible"){left=Math.max(left,r.left);right=Math.min(right,r.right)}
    if(s.overflowY!=="visible"){const mid=(top+bottom)/2;if(mid>r.bottom||mid<r.top)return null;top=Math.max(top,r.top);bottom=Math.min(bottom,r.bottom)}
  }
  if(right-left<2||bottom-top<4||top<0||bottom>win.innerHeight)return null;
  if(chain.some(e=>e.matches(".active,.on")&&css(e).backgroundImage!=="none"))return null;
  const art=d.querySelector(el.closest("#dock")?"canvas.forged":"#sceneBack"),a=art.getBoundingClientRect(),k=art.width/a.width;
  const w=Math.ceil((right-left)*k),h=Math.ceil((bottom-top)*k),g=pen(w,h);
  g.fillStyle=el.closest("#dock")?"#fff":css(d.documentElement).getPropertyValue("--bg"); // Behind a see-through bar, the worst wallpaper.
  g.fillRect(0,0,w,h);
  g.drawImage(art,(left-a.left)*k,(top-a.top)*k,w,h,0,0,w,h);
  const wing=el.closest("#dock.open .wing"),s=wing&&css(wing,"::before");
  if(s&&s.content!=="none"&&s.position==="absolute"){
    const b=wing.getBoundingClientRect(),n=p=>parseFloat(s[p]);
    g.save();g.setTransform(k,0,0,k,-left*k,-top*k);g.filter="blur("+(s.filter.match(/blur\(([\d.]+)/)?.[1]||0)*k+"px)";g.fillStyle=s.backgroundColor;
    g.fillRect(b.left+n("left"),b.top+n("top"),b.width-n("left")-n("right"),b.height-n("top")-n("bottom"));g.restore();
  }
  let seen=fade;
  for(const e of chain){const s=css(e);seen*=+s.opacity;g.globalAlpha=seen;g.fillStyle=s.backgroundColor;g.fillRect(0,0,w,h)}
  const px=g.getImageData(0,0,w,h).data,ink=rgba((hint||css(el)).color),o=ink[3]/255*seen,all=[];
  for(let i=0;i<px.length;i+=16){
    const p=[px[i],px[i+1],px[i+2]],x=light(...p),y=light(...p.map((v,j)=>v*(1-o)+ink[j]*o));
    all.push((Math.max(x,y)+.05)/(Math.min(x,y)+.05));
  }
  return all.sort((x,y)=>x-y)[Math.floor(all.length*.1)];
}
// Is this much of the picture painted? An empty one would make every label look fine.
function drawn(win,name,part){
  const c=win.document.querySelector(name),g=pen(c.width,c.height);g.drawImage(c,0,0);
  const px=g.getImageData(0,0,c.width,c.height).data;let n=0;for(let i=3;i<px.length;i+=4)n+=px[i]>127;
  return n>=part*px.length/4;
}
// Every label as the page opens, and again with its list scrolled so that it sits
// just above the fade, over the brightest part of the picture.
function labels(win){
  win.document.querySelectorAll("details").forEach(e=>e.open=true);
  const d=win.document,found=[],look=el=>{const v=ratio(win,el);if(v!=null)found.push([v,(el.placeholder||el.textContent).trim().replace(/\s+/g," ").slice(0,24),el])};
  const words=[...d.querySelectorAll("#dock *,main *")].filter(e=>!e.closest("svg,select")&&(e.placeholder&&!e.value||[...e.childNodes].some(n=>n.nodeType===3&&n.textContent.trim())));
  for(const el of words){
    const list=el.closest("section"),low=()=>list.getBoundingClientRect().bottom-FADE-el.getBoundingClientRect().bottom;
    if(!list||list.scrollHeight<=list.clientHeight+1){look(el);continue}
    list.scrollTo({top:0,behavior:"instant"});if(low()>=0)look(el);
    list.scrollTo({top:Math.ceil(-low()),behavior:"instant"});look(el);
  }
  return found.sort((a,b)=>a[0]-b[0]);
}
(async()=>{
  if(!document.createElement("canvas").getContext("webgl2")){out("SKIPPED contrast: this browser has no WebGL, so the materials cannot be drawn");return}
  let bad=0,count=0,tried=false;
  const open=async q=>{
    const f=document.createElement("iframe");f.style="width:1000px;height:700px";f.src="pill.html?"+q;document.body.append(f);
    await new Promise(r=>f.onload=r);const d=f.contentDocument;
    d.head.insertAdjacentHTML("beforeend","<style>*,:root,::before{transition:none!important;animation:none!important}</style>");
    await d.fonts.ready;const paint=()=>f.contentWindow.eval("Scenes.draw();paintDock()"); // No animation frames come here.
    paint();await new Promise(r=>setTimeout(r,1500));paint();return f; // The figures load after the first picture.
  };
  const first=await open("page=home"),pairs=Object.entries(first.contentWindow.eval("objectLooks"));first.remove();
  for(const [look,bar] of pairs){
    let least=[99];
    // In the evening the meetings are over, and Demon Slayer turns from water to flame.
    for(const [hour,page] of [...["home","tray","inbox","agenda"].map(p=>["09",p]),...(look==="breath"?["home","tray","inbox","agenda"]:["agenda"]).map(p=>["19",p])]){
      const f=await open("look="+look+"&bar="+bar+"&page="+page+"&hour="+hour),win=f.contentWindow,say=m=>{bad++;out("BAD",look,hour+":41",page,m)};count++;
      if(win.document.querySelector("#dock.flat")||!drawn(win,"canvas.forged",.3)||page!=="home"&&!drawn(win,"#sceneBack",.95))say("the material was not drawn");
      const found=labels(win);if(found.length<(page==="home"?4:10))say("found only "+found.length+" labels");
      const told=new Set();for(const [v,text] of found)if(v<LEAST&&!told.has(text)){told.add(text);say("too dim: "+text+" "+v.toFixed(2))}
      if(found.length&&found[0][0]<least[0])least=[...found[0].slice(0,2),page+" "+hour+":41"];
      if(!tried&&page==="agenda"){tried=true; // The check itself must notice a dim label.
        const el=win.document.querySelector("main button");el.style.color="#5a5a5a";if(!(ratio(win,el)<LEAST))say("a label dimmed on purpose was not noticed")}
      f.remove();
    }
    out("LOWEST",look,least[0].toFixed(2),least[2],least[1]);
  }
  // The lightsaber empties behind its keys.
  for(const level of [100,50,30,10]){
    const f=await open("look=lightblade&bar=lightblade&page=home&battery="+level);count++;
    const found=labels(f.contentWindow);if(found.length<4){bad++;out("BAD lightblade battery",level,"found only",found.length,"labels")}
    for(const [v,text] of found)if(v<LEAST){bad++;out("BAD lightblade battery",level,"too dim:",text,v.toFixed(2))}
    f.remove();
  }
  // A lower menu bar draws the bar smaller, but not the notch.
  for(const high of [37,32,24]){
    const f=await open("look=blackhole&bar=blackhole&page=idle&alerts=0&high="+high),m=f.contentWindow.sent.findLast(m=>m.action==="hang")?.value;count++;
    if(!m){bad++;out("BAD no ring under the notch at",high);f.remove();continue}
    const i=new Image();i.src=m.still;await i.decode();const g=pen(i.width,i.height);g.drawImage(i,0,0);
    const px=g.getImageData(0,0,i.width,i.height).data,ring=[];for(let n=0;n<px.length;n+=4)if(px[n+3]>200)ring.push(n/4%i.width);
    const from=ring.reduce((a,b)=>Math.min(a,b),1/0),to=ring.reduce((a,b)=>Math.max(a,b),0),k=i.width/m.w,off=(from+to+1)/2/k-m.w/2;
    out("RING at "+high+": "+off.toFixed(1)+" from the middle, "+((to-from+1)/k).toFixed(0)+" wide");
    if(Math.abs(off)>2||(to-from+1)/k<185){bad++;out("BAD the ring does not go round the notch at",high)}
    f.remove();
  }
  out("DONE contrast "+count+" bad "+bad);
})();
