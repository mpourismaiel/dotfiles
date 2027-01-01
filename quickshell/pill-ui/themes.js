// Each stop defines the surface, gradient, highlight and secondary accent.
const palettes = {
  ember: ["Ember", "#1b1712", "#43251e", "#ff856a", "#edc885"],
  matcha: ["Matcha & cream", "#151e19", "#354531", "#bbdc94", "#ffe3ad"],
  tide: ["Deep teal", "#081d24", "#144951", "#66e3d2", "#a3caff"],
  berry: ["Cherry mocha", "#241419", "#532036", "#ff91ae", "#f1c591"],
  lilac: ["Digital lavender", "#1c192a", "#403365", "#c2a5ff", "#ffbade"],
  cobalt: ["Midnight cobalt", "#0d152b", "#1d3569", "#94bcff", "#82eddd"]
};
const stops = [[0,"cobalt"],[5,"lilac"],[8,"matcha"],[12,"tide"],[17,"ember"],[20,"berry"],[24,"cobalt"]];
function colorsAt(hour, points=stops, palette=palettes) {
  const h = ((hour % 24) + 24) % 24;
  const i = points.findIndex(([t]) => t > h);
  const [from,a] = points[i-1], [to,b] = points[i];
  const t = (h-from)/(to-from);
  return palette[a].slice(1).map((hex,index) => "#" + [1,3,5].map(j=>{
    const channel = s=>parseInt(s.slice(j,j+2),16);
    return Math.round(channel(hex)*(1-t)+channel(palette[b][index+1])*t)
      .toString(16).padStart(2,"0");
  }).join(""));
}
// Each bar manages the top of the screen in its own way. init.lua and the tests
// read this table too, so it stays plain JSON.
// closed, open and page (with a page below) are [width of one side, height].
// Bars without open are only closed forms, drawn in objects.js. scale: widths are
// for a 37 point menu bar and follow its height. hang: part of it is under the notch.
// bare: other forms, and other words, for a screen without a camera.
// Width: "screen" or "panel" fills that. Height: 0 is the menu bar, below 0 is that much taller.
const bars={
  "original":{"name":"Original","closed":[88,0],"about":"One wide bar that grows into the dashboard."},
  "capsules":{"name":"Capsules","closed":[104,0],"open":[374,-2],"page":[374,-2],"short":222,"gap":8,"bare":{"about":"One bar with every key in it."},"about":"Separate keys on both sides of the notch."},
  "satellites":{"name":"Satellites","closed":[172,24],"open":[430,50],"page":[430,50],"short":250,"gap":10,"bare":{"about":"Separate pills for the meeting, the time and your notices. The gaps let clicks through.","closed":[150,24],"open":[385,50],"page":[385,50]},"about":"Separate pills with real gaps, dark at rest and paper white when open."},
  "island":{"name":"Island","closed":[66,0],"open":[152,132],"page":["panel",-2],"bare":{"about":"Small at rest, then grows down as one shape with the page.","open":[190,132]},"gap":0,"about":"Hugs the notch, then grows down as one shape with the page."},
  "line":{"name":"Line","closed":[118,5],"open":["screen",-2],"page":["screen",-2],"gap":0,"about":"Almost no space: a thin line of your day. Opens edge to edge."},
  "side":{"name":"One side","closed":[172,0],"open":[422,-2],"page":[422,-2],"gap":8,"right":true,"bare":{"about":"A small bar with icons only."},"about":"Only right of the notch. The menus on the left stay free."},
  "beads":{"name":"Beads","closed":[94,0],"open":[212,64],"page":[212,64],"gap":0,"about":"Round beads that swell under the pointer. One bead for each alert."},
  "fan":{"name":"Fan","closed":[10,-24],"open":[152,176],"page":[10,-24],"bare":{"about":"A small tab that opens as a fan.","closed":[75,0],"page":[75,0]},"gap":0,"about":"Sits under the notch and leaves both sides free. Opens as a fan."},
  "sword":{"name":"Dragonslayer","closed":[206,0],"open":[374,-2],"page":[374,-2],"short":262,"gap":8,"scale":true,"hang":true,"bare":{"about":"A slab of raw iron. Blood runs further along it as a meeting gets close."},"about":"A slab of raw iron through the notch. Blood runs further along it as a meeting gets close."},
  "lightblade":{"name":"Lightsaber","closed":[200,0],"open":[374,-2],"page":[374,-2],"short":262,"gap":8,"scale":true,"about":"The blade is your battery. It turns red under 20%."},
  "racer":{"name":"Formula 1","closed":[200,0],"open":[374,-2],"page":[374,-2],"short":262,"gap":8,"scale":true,"about":"The rear light blinks and the brakes glow before a meeting."},
  "koobideh":{"name":"Koobideh","closed":[206,0],"open":[374,-2],"page":[374,-2],"short":262,"gap":8,"scale":true,"about":"One grilled tomato for each alert, up to three."},
  "slinger":{"name":"Spider-Verse","closed":[126,0],"open":[374,-2],"page":[374,-2],"short":262,"gap":8,"scale":true,"hang":true,"bare":{"about":"Hangs by a thread and swings when an alert lands."},"about":"Hangs from the notch by a thread and swings when an alert lands."},
  "ink":{"name":"Venom","closed":[128,0],"open":[374,-2],"page":[374,-2],"short":262,"gap":8,"scale":true,"hang":true,"bare":{"about":"It is alive. Its eyes turn red for alerts and close in private."},"about":"The notch is alive. Its eyes turn red for alerts and close in private."},
  "blackhole":{"name":"Gargantua","closed":[196,0],"open":[374,-2],"page":[374,-2],"short":262,"gap":8,"scale":true,"hang":true,"bare":{"about":"Light bends round it and burns brighter before a meeting."},"about":"Light bends round the notch and burns brighter before a meeting."},
  "blast":{"name":"Kamehameha","closed":[204,0],"open":[374,-2],"page":[374,-2],"short":262,"gap":8,"scale":true,"bare":{"about":"A beam that grows before a meeting."},"about":"A beam goes into the notch and comes out bigger. It grows before a meeting."},
  "katana":{"name":"Raiden","closed":[212,0],"open":[374,-2],"page":[374,-2],"short":262,"gap":8,"scale":true,"bare":{"about":"Lightning runs along the sheath. More for more alerts."},"about":"The notch is the sheath. More lightning for more alerts."},
  "nichirin":{"name":"Nichirin","closed":[212,0],"open":[374,-2],"page":[374,-2],"short":262,"gap":8,"scale":true,"about":"A black blade in water. After five in the evening the water becomes flame."}
};
// "theme" is the palette id, kept under that name so saved settings still work.
// "look" is what the interface calls a Theme.
// id: [name, detail, category, characters, what it does, riddle for its easter egg]
const looks = {
  swordsman:["Berserk","Guts’ Dragonslayer","Objects","Dramatic Reacts","The blade is raw iron. Blood runs further along it before a meeting.","When the sun goes black."],
  breath:["Demon Slayer","Water and flame","Objects","Dramatic Reacts","Water Breathing by day. After five it turns to flame.","In, and out."],
  slinger:["Spider-Verse","Black suit, red web","Objects","Playful Reacts","He hangs by a thread and swings when an alert lands.","What comes with great power."],
  blast:["Dragon Ball","Kamehameha","Objects","Dramatic Playful Reacts","The wave grows before a meeting.","More than nine thousand."],
  ink:["Venom","Too many teeth","Objects","Dramatic Reacts","Its eyes turn red for alerts and close in private.","How it says I."],
  lightblade:["Star Wars","A lightsaber","Objects","Dramatic Reacts","The blade is your battery. It turns red under 20%.","May it be with you."],
  horizon:["Interstellar","The black hole","Objects","Dramatic Reacts","A full battery burns brighter. Each alert is a star in orbit.","What gravity makes of you. Also dinner."],
  racer:["Formula 1","Paint and carbon","Objects","Dramatic Reacts","The brakes glow and the rear light blinks before a meeting.","What the wall says on the radio."],
  katana:["Raiden","A katana in a storm","Objects","Dramatic Reacts","More lightning for more alerts.","It never strikes twice."],
  koobideh:["Koobideh","Lamb over coals","Objects","Playful Reacts","One grilled tomato for each alert.","The red powder on top."],
  voyage:["One Piece","Sea chart and straw hat","Adventures","Bright Playful Reacts","The ship crosses the page once a day. Mail floats by in bottles.","The captain’s favourite food."],
  walls:["Attack on Titan","Stone, steam and cables","Adventures","Dramatic Reacts","Four alerts or a meeting, and it looks over the wall.","What is behind it."],
  quest:["8-bit Quest","Your day as a game","Adventures","Playful Reacts","Hearts are battery, slimes are alerts, coins are tasks. A meeting is the boss.","What happens after enough experience."],
  haunted:["Haunted House","Nobody is home","Adventures","Dramatic Playful Reacts","A window lights up for each alert. Ghosts come out after dark.","Three letters behind a door."],
  cyberpunk:["Cyberpunk 2077","Cut and lit","Machines","Dramatic","A drone advertises your next meeting.","What a netrunner does to a firewall."],
  phosphor:["The Matrix","Green terminal","Machines","Dramatic","The tube refreshes and hums.","What your alarm tells you to do."],
  system84:["Macintosh 1984","One-bit desktop","Machines","Bright Playful","Eyes in the title bar follow the pointer.","Round, with a lit fuse."],
  watch:["Casio","Quartz LCD","Machines","Bright Calm","A runner covers the seconds.","The button that glows at night."],
  robot:["Robot","Dot display","Machines","Playful","It watches the pointer. The gears turn faster when it is louder.","Do the robot."],
  aquarium:["Aquarium","A tank behind the glass","Little worlds","Calm Playful Reacts","The water stands as high as your battery. One more fish for each alert.","The largest guest there is."],
  cat:["Cat","It lives here now","Little worlds","Playful Reacts","It watches the pointer and sleeps when you stop. Alerts are mice.","What it says at 5 a.m."],
  ants:["Ant Farm","Busy underground","Little worlds","Playful Reacts","They carry your open tasks. Alerts send more ants.","Lunch on a blanket."],
  globe:["Snow Globe","A village in glass","Little worlds","Calm Reacts","Move fast to stir the snow. It falls harder when it snows outside.","What you do to one."],
  popup:["Pop-up Book","Cut paper","Little worlds","Bright Playful Reacts","The scenery stands up when a page opens. Alerts fly in as paper planes.","It breathes paper fire."],
  editorial:["Editorial","Warm serif","Quiet","Calm","Dust drifts through lamplight.","The first word a newspaper seller shouts."],
  classic:["Classic","The dashboard, redrawn","Quiet","Calm","Opens as one panel with every tool, under the sky of the hour.","It rises on hot air."],
  orbit:["Orbit","Quiet charcoal","Quiet","Calm","Planets circle the notch, with a moon for each alert.","How a comet borrows speed."],
  girih:["Girih","Star tilework","Quiet","Calm Reacts","A new star pattern grows from the notch every day.","A pattern without an end."],
  lava:["Lava Lamp","Slow and warm","Quiet","Calm Playful Reacts","The volume is the heat.","A very good word in 1969."]
};
// Object themes: picking one also sets this bar, open and closed. init.lua reads it.
const objectLooks={"swordsman":"sword","breath":"nichirin","slinger":"slinger","blast":"blast","ink":"ink","lightblade":"lightblade","horizon":"blackhole","racer":"racer","katana":"katana","koobideh":"koobideh"};
// These keep a clear strip of scenery under each page. init.lua reads this list.
const worldLooks=["swordsman","breath","slinger","blast","ink","lightblade","horizon","racer","katana","koobideh","aquarium","girih","popup","ants","cat","lava","haunted","globe","quest","voyage","walls"];
const stageHeight=72;
const fixedLooks=["system84","watch",...worldLooks], skyLooks=["editorial","orbit","classic"];
let theme = "own", look = "editorial", lastSurface = "";
function paint(now = new Date()) {
  const doc=document.documentElement;
  doc.dataset.theme=look;
  const custom=validPalette(journal.colors), own=fixedLooks.includes(look)||(theme==="own"&&!custom);
  const living=!own&&!custom&&theme==="sky"&&skyLooks.includes(look);
  doc.classList.toggle("living",living);
  doc.classList.toggle("staged",worldLooks.includes(look)&&!["idle","home"].includes(data.page));
  doc.classList.toggle("forged",!!objectLooks[look]);
  doc.classList.toggle("recolored",!own);
  if(living)skyBackdrop(now);
  doc.classList.toggle("daylit",living&&skyLight(now));
  const colors = own ? [] : custom ? journal.colors : theme==="sky" ? skyColors(now) : theme==="auto" ? colorsAt(now.getHours()+now.getMinutes()/60) : palettes[theme].slice(1);
  ["--bg","--glow","--red","--gold"].forEach((name,i)=>
    colors[i]?doc.style.setProperty(name,colors[i]):doc.style.removeProperty(name));
  // Alerts and the desktop bar follow the same theme.
  const light=living&&skyLight(now), surface=JSON.stringify([look,colors,data.closedBar,light]);
  if(surface!==lastSurface){lastSurface=surface;send("surface",{look,colors,light,bar:data.closedBar})}
}
function validPalette(colors){
  if(!Array.isArray(colors)||colors.length!==4||!colors.every(c=>/^#[0-9a-f]{6}$/i.test(c)))return false;
  const bg=Math.max(...colors.slice(0,2).map(brightness));
  return bg<.13 && colors.slice(2).every(c=>(brightness(c)+.05)/(bg+.05)>=3);
}
// The words for a screen without a camera leave the notch out.
const barWords=id=>HOST.camera===false&&bars[id].bare?.about||bars[id].about;
const lookWords=id=>HOST.camera===false?looks[id][4].replace("the notch","the bar"):looks[id][4];
// A small drawing of the top of a screen with this bar on it. A canvas has its shape from
// the start, so the list does not jump when it is painted.
function barSketch(id,form){
  if(objects[id])return Forge.ready()?'<canvas class="barSketch real" '+(form==="open"?'width="940" height="37"':'width="640" height="'+(37+Math.min(60,objects[id].deep||0))+'"')+' data-bar="'+id+'" data-form="'+form+'"></canvas>':objectSketch(id);
  const r=(x,y,w,h,round=2)=>'<rect x="'+x+'" y="'+y+'" width="'+w+'" height="'+h+'" rx="'+round+'"/>', c=(x,y,n)=>'<circle cx="'+x+'" cy="'+y+'" r="'+n+'"/>';
  const faint=(...a)=>'<g opacity=".5">'+r(...a)+'</g>';
  const both=(x,y,w,h,round)=>r(60-x-w,y,w,h,round)+r(60+x,y,w,h,round);
  const art={
    original:{closed:r(31,0,58,8,3),open:r(20,0,80,30,6)},
    capsules:{closed:both(15,1,13,6,3),open:both(15,1,17,7,3)+both(34,1,17,7,3)},
    satellites:{closed:r(16,0,12,5,2.5)+r(30,0,14,5,2.5)+r(76,0,14,5,2.5),open:r(3,3,41,8,4)+faint(76,3,18,8,4)+r(96,3,22,8,4)},
    island:{closed:r(36,0,48,8,4),open:r(29,0,62,27,8)},
    line:{closed:r(28,0,64,1.8,.9),open:r(0,0,120,9,0)},
    side:{closed:r(75,1,24,6,3),open:r(75,1,43,7,3)},
    beads:{closed:c(41,4,3)+c(79,4,2)+c(85,4,2)+c(91,4,2),open:[40,31,22,80,89,98].map((x,i)=>c(x,i===1?7:4.5,i===1?6.5:3.6)).join("")},
    fan:{closed:r(43,0,34,13,7),open:[0,1,2,3,4,5,6].map(i=>c(60-34*Math.cos(Math.PI*(i+.35)/6.7),4+25*Math.sin(Math.PI*(i+.35)/6.7),4)).join("")}
  };
  if(HOST.camera===false)Object.assign(art,{capsules:{closed:r(46,1,28,6,3),open:r(24,1,72,7,3)},satellites:{closed:r(36,0,14,6,3)+r(52,0,16,6,3)+r(70,0,14,6,3),open:r(13,3,41,8,4)+faint(56,3,24,8,4)+r(82,3,25,8,4)},side:{closed:r(48,1,24,6,3),open:r(39,1,42,7,3)},fan:{...art.fan,closed:r(46,0,28,8,4)}});
  return '<svg class="barSketch" viewBox="0 0 120 34" aria-hidden="true">'+art[id][form]+(HOST.camera===false?"":'<rect class="camera" x="46" y="0" width="28" height="7" rx="2.5"/>')+'</svg>';
}
let lookShelf="",mixBars=false;
const lookGroups=()=>[...new Set(Object.values(looks).map(l=>l[2]))];
function lookTile(id){
  const [title,detail]=looks[id],bar=objectLooks[id];
  return '<button data-theme="'+id+'" data-action="look" data-value="'+id+'" aria-pressed="'+(look===id)+'" class="'+(bar?"object":"")+'" title="'+esc(lookWords(id))+'"><canvas></canvas>'+(bar?"":'<b>'+clock().slice(0,5)+'</b>')+'<span>'+title+'</span><small>'+detail+'</small></button>';
}
// One tap on a theme changes its pages, and for an object theme the bar too.
function appearance(){
  const groups=lookGroups(), inGroup=g=>Object.keys(looks).filter(id=>looks[id][2]===g);
  if(!["All","Colours","Bar","For you",...groups].includes(lookShelf))lookShelf="All";
  const tab=(id,label,count)=>btn("<span>"+label+"</span>"+(count?"<em>"+count+"</em>":""),"browse",id,lookShelf===id?"active":"");
  const settings='<hr>'+tab("Colours","Colours")+tab("Bar","Bar")+tab("For you","For you",data.suggest?.next&&!data.private?1:"");
  const nav='<nav>'+tab("All","All themes",Object.keys(looks).length)+groups.map(g=>tab(g,g,inGroup(g).length)).join("")+settings+'</nav>';
  if(lookShelf==="Colours")return nav+'<div class="shelf"><h4>Colours</h4>'+colourChoices()+'</div>';
  if(lookShelf==="Bar")return nav+barChoices();
  if(lookShelf==="For you")return nav+suggestPage();
  const shown=groups.filter(g=>lookShelf==="All"||lookShelf===g), [name,,,,,riddle]=looks[look], does=lookWords(look);
  const lists=shown.map(g=>'<h4>'+g+(g===groups[0]?" · the bar changes too":"")+'</h4><div class="looks">'+inGroup(g).map(lookTile).join("")+'</div>').join("");
  // Satellites is a bar, so it goes with every theme. One tap picks it, from the first page.
  const on=data.openBar==="satellites"&&data.closedBar==="satellites";
  const apart=lookShelf==="All"?'<h4>Bar · your theme stays</h4><div class="bars barPick">'+btn(barSketch("satellites","closed")+barSketch("satellites","open")+'<span><strong>Satellites</strong>'+barWords("satellites")+'</span>',"layout","satellites",on?"active":"",barWords("satellites"))+'</div>':"";
  return nav+'<div class="shelf stageList"><div class="lookStage" data-theme="'+look+'"><canvas data-value="'+look+'"></canvas>'+(objectLooks[look]?"":"<b>"+clock().slice(0,5)+"</b>")+'<div><strong>'+name+'</strong><span>'+does+'</span><small>Secret word for Apps: “'+riddle+'”</small></div>'+btn("▶ Play","show","","","Play its short show")+'</div><div class="shelfList">'+apart+lists+'</div></div>';
}
// Every bar once: closed above, open below. A tap sets both; Mix sets them apart.
function barChoices(){
  const openOf=id=>bars[id].open||id==="original", tile=(id,action,on,forms)=>
    btn(forms.map(f=>barSketch(id,f)).join("")+'<span>'+bars[id].name+'</span>',action,id,on?"active":"",barWords(id));
  const grid=(ids,action,now,forms)=>'<div class="bars">'+ids.map(id=>tile(id,action,now(id),forms)).join("")+'</div>';
  const plain=Object.keys(bars).filter(id=>!objects[id]), things=Object.keys(bars).filter(id=>objects[id]);
  const both=id=>data.openBar===id&&data.closedBar===id, mixed=mixBars||data.openBar!==data.closedBar;
  const body=mixed?'<h4>At rest</h4>'+grid([...things,...plain],"closedBar",id=>data.closedBar===id,["closed"])+'<h4>Open</h4>'+grid([...things,...plain].filter(openOf),"openBar",id=>data.openBar===id,["open"]):
    '<h4>Objects</h4>'+grid(things,"layout",both,["closed","open"])+'<h4>Simple</h4>'+grid(plain,"layout",both,["closed","open"]);
  return '<div class="shelf"><div class="shelfList barList">'+body+(data.private?"":'<h4>Clock</h4><div class="segments">'+btn(journal.twelve?"12-hour clock":"24-hour clock","hourMode")+'</div>')+'</div>'+
    '<div class="lookNote"><div><strong>'+bars[data.closedBar||"original"].name+'</strong> '+barWords(data.closedBar||"original")+'</div>'+btn(mixed?"Use one bar":"Mix two bars","mixBars")+'</div></div>';
}
function colourChoices(){
  if(fixedLooks.includes(look))return '<p>'+looks[look][0]+' keeps its own colours.</p>';
  const tile=(id,label,colors)=>
    `<button data-action="theme" data-value="${id}" aria-pressed="${theme===id&&!validPalette(journal.colors)}">
      <span class="sample" style="background:linear-gradient(112deg,${colors.join(",")})"></span>${label}</button>`;
  const sky=(id,label,colors)=>'<button data-action="skyStyle" data-value="'+id+' theme" aria-pressed="'+(theme==="sky"&&!validPalette(journal.colors)&&(minimalSky()?"minimal":"real")===id)+'"><span class="sample" style="background:linear-gradient(112deg,'+colors+')"></span>'+label+'</button>';
  // The page itself may be fading between colours or wear a palette, so ask a fresh element.
  const names=["--bg","--glow","--red","--gold"], read=el=>names.map(n=>getComputedStyle(el).getPropertyValue(n).trim());
  const probe=document.createElement("i");probe.dataset.theme=look;document.head.append(probe);
  const pure=read(probe), now=read(document.documentElement);probe.remove();
  const hex=c=>/^#[0-9a-f]{6}$/i.test(c)?c:"#"+(c.match(/\d+/g)||[0,0,0]).slice(0,3).map(n=>(+n).toString(16).padStart(2,"0")).join("");
  return '<div class="choices">'+tile("own","Theme colours",pure)+sky("real","Living sky","#ffb765,#66b2f0,#d4545a,#0d1839")+sky("minimal","Minimal sky","#66b2f0,#a5d6f8")+
      tile("auto","Follow the sun",stops.map(([,id])=>palettes[id][3]))+
      Object.entries(palettes).map(([id,[name,...c]])=>tile(id,name,c)).join("")+'</div>'+
      (data.private?"":'<div class="customColors">'+["Background","Glow","Accent","Second"].map((label,i)=>
        '<label>'+label+'<input type="color" value="'+hex(now[i])+'"></label>').join("")+
        btn("Apply","customize")+btn("Reset","resetColors")+'</div><small id="contrast"></small>');
}
let thumbsAgain;
const thumbsLater=()=>{clearTimeout(thumbsAgain);thumbsAgain=setTimeout(()=>{thumbKept.clear();paintThumbs()},60)};
// The first drawing of an object compiles its material, which takes a while. So only what
// is on screen is drawn, one at a time, and a drawing is kept for when the page is drawn again.
const thumbKept=new Map();
let thumbQueue=[],thumbTimer=0,thumbFirst=false;
const thumbKey=c=>[c.className,c.dataset.bar||c.dataset.value||c.parentElement.dataset.value,c.dataset.form,c.clientWidth,c.clientHeight].join();
let thumbWatch=null;
const thumbSeen=()=>new IntersectionObserver(seen=>{
  thumbQueue.push(...seen.filter(e=>e.isIntersecting).map(e=>(thumbWatch.unobserve(e.target),e.target)));nextThumb();
},{rootMargin:"60px"});
function paintThumbs(){
  thumbWatch?.disconnect();thumbWatch??=thumbSeen();thumbQueue=[];thumbFirst=!thumbKept.size;
  root.querySelectorAll(".looks canvas,.lookStage canvas,canvas.barSketch").forEach(c=>{
    const old=thumbKept.get(thumbKey(c));
    if(!old)return thumbWatch.observe(c);
    c.width=old.width;c.height=old.height;c.getContext("2d").drawImage(old,0,0);
  });
}
function nextThumb(){
  if(thumbTimer||!thumbQueue.length)return;
  thumbTimer=setTimeout(()=>{
    thumbTimer=0;
    const c=thumbQueue.shift();
    if(!c)return; // The page was drawn again and starts its own list.
    const bar=c.dataset.bar||objectLooks[c.dataset.value||c.parentElement.dataset.value];
    if(bar&&!Forge.warm(["bar:"+forgeId(bar),...(c.dataset.bar?[]:["page:"+({sword:"dragonslayer"}[bar]||bar)])])){
      if(root.contains(c))thumbQueue.push(c); // The others can go first while this one is made.
      return nextThumb();
    }
    if(root.contains(c)){paintThumb(c);thumbKept.set(thumbKey(c),c)}
    nextThumb();
  },thumbFirst?320:12); // The page lands first.
  thumbFirst=false;
}
function paintThumb(c){
  if(!c.matches(".barSketch"))return Scenes.thumb(c,c.dataset.value||c.parentElement.dataset.value,c.parentElement);
  const w=c.clientWidth,bar=c.dataset.bar,open=c.dataset.form==="open",R=open?374:bars[bar].closed[0],unit=w/(open?940:640),span=w/unit,hang=open?0:Math.min(60,objects[bar].deep||0);if(!w)return;
  const go=()=>forgeArt(bar,{on:c,w,h:(37+hang)*unit,unit,open,reach:[(span-185)/2,(span-185)/2],t:4,state:{battery:80,alerts:3,near:0},again:go});go();
}
const reduced = matchMedia("(prefers-reduced-motion: reduce)");
// A page that closes, or makes room for another, fades out as a copy that takes no
// clicks. Turning back halfway goes on from what is on screen, so nothing blinks.
let oldPage=null, shownBefore=0, shownNow=1;
const carded=page=>page&&!["idle","home"].includes(page);
const clear=e=>e?+getComputedStyle(e).opacity:0;
function leavePage(){
  shownBefore=clear(oldPage);oldPage?.remove();oldPage=null;
  if(!carded(root.className))return;
  shownNow=clear(root);
  const at=[root.offsetLeft,root.offsetTop,root.offsetWidth,root.offsetHeight], places=[...root.querySelectorAll("*")].filter(e=>e.scrollTop).map(e=>[e,e.scrollTop]);
  const gone=oldPage=root.cloneNode(false);
  gone.append(...root.childNodes);gone.classList.add("leaving");gone.inert=true;gone.setAttribute("aria-hidden","true");
  gone.style.cssText=["left","top","width","height"].map((k,i)=>k+":"+at[i]+"px").join(";");
  document.body.append(gone);
  places.forEach(([e,top])=>e.scrollTo({top,behavior:"instant"}));
  gone.animate([{opacity:shownNow},{opacity:0}],{duration:150,easing:"ease-out",fill:"forwards"}).onfinish=()=>{gone.remove();if(oldPage===gone)oldPage=null};
}
function dropPage(next,prev,width,height){
  root.getAnimations().filter(a=>a.id==="resize").forEach(a=>a.cancel());
  if(!carded(next.page))return;
  const ease="cubic-bezier(.22,.7,.2,1)";
  if(!carded(prev.page)){ // Mahdi's timing: the page drops out of the bar.
    root.animate([{opacity:shownBefore,transform:"translateY("+-14*(1-shownBefore)+"px) scale("+(1-.025*(1-shownBefore))+")"},{opacity:1,transform:"none"}],{duration:240,easing:ease,id:"resize"});
    return;
  }
  // From page to page the card stays and grows. Only what is on it changes.
  const dx=Math.max(0,(width-(prev.panel?.w??width))/2), dy=Math.max(0,height-(prev.panel?.h??height));
  if(shownNow<1)root.animate([{opacity:shownNow},{opacity:1}],{duration:160,easing:ease,id:"resize"});
  if(dx||dy)growPage(dx,dy,220);
  for(const part of root.children)if(part.tagName!=="CANVAS")part.animate([{opacity:0},{opacity:1}],{duration:160,easing:"ease-out"});
}
function growPage(dx,dy,duration){
  const style=getComputedStyle(root), round=" round "+style.borderBottomLeftRadius+")";
  if(style.clipPath==="none")root.animate([{clipPath:"inset(0 "+dx+"px "+dy+"px"+round},{clipPath:"inset(0 0px 0px"+round}],{duration,easing:"cubic-bezier(.22,.7,.2,1)",id:"resize"});
}
function movePanel(next,prev){
  const oldWidth=parseFloat(root.style.width);
  if(next.page!==prev.page)fitWindows();
  const width=next.panel?.w??next.width-(next.page==="idle"?24:68), height=next.panel?.h??next.height;
  root.style.width=width+"px";
  root.style.height=height+"px";
  if(next.layout==="capsules"){
    if(prev.page && next.page!==prev.page && !reduced.matches)dropPage(next,prev,width,height);
    return;
  }
  if(!prev.page || next.page===prev.page || reduced.matches) return;
  root.getAnimations().filter(a=>a.id==="resize").forEach(a=>a.cancel());
  const timing={duration:480,easing:"cubic-bezier(.22,.7,.2,1)",id:"resize"};
  root.animate([{transform:"scale("+oldWidth/width+","+prev.height/next.height+")"},
    {transform:"scale(1)"}],timing);
  for(const child of root.children) child.animate([
    {opacity:0,transform:"translateY(-10px)"},{opacity:1,transform:"translateY(0)"}
  ],{...timing,duration:460,delay:60,fill:"backwards"});
}
