let weather={}, previewHour=null;
const zoneName=()=>Intl.DateTimeFormat().resolvedOptions().timeZone;
const conditions=c=>c===0?"Clear":c===1?"Mostly clear":c===2?"Partly cloudy":c===3?"Overcast":
 c<50?"Fog":c<60?"Drizzle":c<70?"Rain":c<80?"Snow":c<85?"Showers":c<90?"Snow showers":"Thunderstorms";
const degrees=n=>Math.round(n)+"°";
// Each time of day: the sky from its top to the horizon, the far and near hills and the
// clouds, then the palette for text and controls. By day the palette is light.
const stages=[
 ["Midnight",["#02040d","#060c20","#0c1734","#152446","#0a1428","#050a17","#26355a"],["#0a1124","#1c2a50","#a8baff","#eef0ff"]],
 ["Night",["#060b20","#0d1839","#1a2a57","#2c3f70","#111d38","#090f22","#34456f"],["#0d152e","#28376a","#a8baff","#eef0ff"]],
 ["Dawn",["#121b45","#353568","#7d4f7c","#d3806f","#2c274f","#171531","#7a5684"],["#1f2148","#7d4f7c","#ffb9a0","#ffdcae"]],
 ["Sunrise",["#33508f","#77659c","#d0716f","#ffb765","#5b3f63","#2f2344","#f3a58c"],["#33305f","#c76a68","#ffbb90","#ffe2a6"]],
 ["Morning",["#5fa9e4","#94cbf2","#cfe8f7","#fff0cf","#a5cbc4","#79b08d","#ffffff"],["#dfeefa","#ffe7bd","#0b5a9f","#8a5000"],true],
 ["Noon",["#2f8be0","#66b2f0","#a5d6f8","#dcf1fd","#93c4c4","#62a673","#ffffff"],["#d3e9fb","#8cc6f3","#07508f","#7f4b00"],true],
 ["Afternoon",["#5b9fd8","#9cc5e0","#e6dcc0","#ffd48c","#c3b083","#9a9455","#fff4dc"],["#f2ebdc","#ffd48c","#94400a","#76510a"],true],
 ["Sunset",["#2f3170","#7c3f7c","#d4545a","#ff9d45","#5a2a52","#2c1735","#f0836b"],["#3f2450","#cf5558","#ffb088","#ffd894"]],
 ["Dusk",["#0f1539","#2a2759","#593a6d","#a4586a","#221b41","#110f27","#5a4470"],["#1b1b41","#593a6d","#e5b0d8","#ffd3b8"]]
];
const stageOf=name=>stages.findIndex(s=>s[0]===name);
function solar(now){
 const report=weather.report;
 const h=previewHour??(now.getHours()+now.getMinutes()/60);
 const i=report?.daily.time.indexOf(key(now))??-1;
 const time=(name,fallback)=>{
   if(i<0 || report.timezone!==zoneName() || !report.daily[name][i])return fallback;
   const [a,b]=report.daily[name][i].slice(11).split(":").map(Number);
   return a+b/60;
 };
 // Far north the sun can stay up or down all day. Keep every stage in order there.
 let dawn=Math.max(2,time("sunrise",6)), dusk=Math.min(22,time("sunset",18));
 if(dusk-dawn<5){const middle=Math.min(19,Math.max(5,(dawn+dusk)/2));dawn=middle-2.5;dusk=middle+2.5}
 const noon=(dawn+dusk)/2, daylight=h>=dawn && h<dusk;
 // When each stage is at its fullest. Between two of them the sky blends.
 const points=[[0,"Midnight"],[dawn-1.4,"Night"],[dawn-.5,"Dawn"],[dawn+.2,"Sunrise"],[dawn+1.3,"Morning"],[noon,"Noon"],
   [dusk-1.4,"Afternoon"],[dusk-.2,"Sunset"],[dusk+.5,"Dusk"],[dusk+1.3,"Night"],[24,"Midnight"]].map(([t,name])=>[t,stageOf(name)]);
 const next=points.findIndex(([t])=>t>h), [a,from]=points[next-1], [b,to]=points[next];
 const phase=(h-a)/(b-a)<.5?from:to;
 const progress=daylight?(h-dawn)/(dusk-dawn):((h-dusk+24)%24)/(24-dusk+dawn);
 return {h,phase,daylight,progress,dawn,dusk,points};
}
// The controls take the palette of the stage. Only the sky behind them blends, so
// text never passes through a tone it cannot be read on.
const skyColors=now=>stages[solar(now).phase][2];
const skyLight=now=>!!stages[solar(now).phase][3];
const skyTones=now=>{const {h,points}=solar(now);return colorsAt(h,points,stages.map(s=>["",...s[1]]))};
function skyTick(){
 updateMeetingStates();
 paint();drawSky();send("weather",zoneName());
}
const inkOn=now=>skyLight(now)?"#0d2b45":"#efe9dd";
const brightness=c=>[1,3,5].reduce((sum,p,i)=>{
 const x=parseInt(c.slice(p,p+2),16)/255;
 return sum+[.2126,.7152,.0722][i]*(x<=.04045?x/12.92:((x+.055)/1.055)**2.4);
},0);
const veiled=(a,b,t)=>"#"+[1,3,5].map(p=>Math.round(parseInt(a.slice(p,p+2),16)*t+parseInt(b.slice(p,p+2),16)*(1-t)).toString(16).padStart(2,"0")).join("");
const readable=(a,b)=>{const [x,y]=[brightness(a),brightness(b)].sort((m,n)=>n-m);return (x+.05)/(y+.05)};
// The thinnest veil of the page's colour that keeps text readable on the sky.
function skyVeil(now){
 const [bg]=skyColors(now), tones=skyTones(now).slice(0,3), ink=inkOn(now);
 let veil=.12;
 while(veil<.8&&tones.some(tone=>readable(ink,veiled(bg,tone,veil))<4.5))veil+=.04;
 return veil;
}
// Days since a known new moon, as a part of one lunar month.
const moonAge=now=>((((now-Date.UTC(2000,0,6,18,14))/864e5)/29.530588)%1+1)%1;
function moonShape(age,r){
 const lit=Math.cos(2*Math.PI*age), waxing=age<.5;
 const edge=Math.abs(lit)*r, bulge=(lit<0)===waxing?1:0;
 return `M0 ${-r}A${r} ${r} 0 0 ${waxing?1:0} 0 ${r}A${edge} ${r} 0 0 ${bulge} 0 ${-r}Z`;
}
// One picture for the pages, the weather card and the capsules: sky, sun or moon,
// stars, clouds and hills, drawn to size so nothing is stretched.
function skyArt(now,w,h){
 const {progress,daylight,dawn,dusk,h:hour}=solar(now), [top,upper,low,horizon,far,near,cloud]=skyTones(now);
 const ground=h*.8, x=w*(.1+.8*progress), height=Math.sin(Math.PI*progress);
 const y=ground+h*.05-(ground+h*.05-21)*height; // Highest in the empty middle of the page's header.
 const glow=1-Math.min(1,height*2.2), unit=Math.min(w/9,h/6,46);
 const dark=Math.max(0,Math.min(1,Math.max(dawn-.2-hour,hour-dusk-.2)));
 let art=`<defs><linearGradient id="s" x2="0" y2="1"><stop stop-color="${top}"/><stop offset=".36" stop-color="${upper}"/><stop offset=".66" stop-color="${low}"/><stop offset=".84" stop-color="${horizon}"/></linearGradient>
 <radialGradient id="g"><stop stop-color="${glow>.4?"#ffcf7a":"#fffbe8"}" stop-opacity=".95"/><stop offset=".16" stop-color="${glow>.4?"#ff9f55":"#fff3c4"}" stop-opacity=".55"/><stop offset=".45" stop-color="${glow>.4?"#ff7a4a":"#ffefc0"}" stop-opacity=".2"/><stop offset="1" stop-color="#fff0c0" stop-opacity="0"/></radialGradient>
 <radialGradient id="m"><stop stop-color="#cfdcff" stop-opacity=".34"/><stop offset="1" stop-color="#cfdcff" stop-opacity="0"/></radialGradient>
 <radialGradient id="c"><stop offset=".3" stop-color="${cloud}"/><stop offset="1" stop-color="${cloud}" stop-opacity="0"/></radialGradient>
 <linearGradient id="n" x2="0" y2="1"><stop stop-color="${near}"/><stop offset="1" stop-color="${far}"/></linearGradient></defs><rect width="${w}" height="${h}" fill="url(#s)"/>`;
 if(dark){
   // A fixed scatter. The last digits of a sine look random and never change.
   const at=n=>{const v=Math.sin(n*127.1)*43758.5453;return v-Math.floor(v)};
   let stars="";
   for(let i=1;i<=Math.min(110,w*h/2600+14);i++){const size=.35+at(i+9)**4*1.1;
     stars+=`<circle cx="${(at(i)*w).toFixed(1)}" cy="${(at(i+300)*ground*.95).toFixed(1)}" r="${size.toFixed(2)}" opacity="${(.35+at(i+60)*.6).toFixed(2)}"/>`}
   art+=`<g fill="#eef3ff" opacity="${dark.toFixed(2)}">${stars}</g>`;
 }
 if(daylight){
   const r=unit*(.42+.2*glow);
   art+=`<circle cx="${x}" cy="${y}" r="${unit*(4.2+2.4*glow)}" fill="url(#g)"/><circle cx="${x}" cy="${y}" r="${r}" fill="${glow>.4?"#ffe3a3":"#fffdf2"}"/>`;
 }else if(dark>.3){
   const r=unit*.46, age=moonAge(now);
   art+=`<g transform="translate(${x} ${y})" opacity="${dark.toFixed(2)}"><circle r="${unit*2.6}" fill="url(#m)"/><circle r="${r}" fill="#8fa3d6" opacity=".13"/><path d="${moonShape(age,r)}" fill="#e9eefc" opacity=".82"/></g>`;
 }
 // Soft edges make a cloud. Each is a few round puffs that fade out.
 const puff=(cx,cy,k,o)=>`<g transform="translate(${cx*w} ${cy*h}) scale(${k*unit/40})" opacity="${o}">`+
   [[-46,6,30,15],[-22,-4,34,22],[8,-9,38,26],[36,0,32,19],[58,8,26,12],[2,9,66,12]].map(([a,b,rx,ry])=>`<ellipse cx="${a}" cy="${b}" rx="${rx}" ry="${ry}" fill="url(#c)"/>`).join("")+'</g>';
 const cover=weather.offline?1:weather.report?.current?.weather_code??1;
 const clouds=[[.2,.2,.8],[.79,.3,1],...(cover>=2?[[.5,.13,1.15],[.36,.42,.9]]:[]),...(cover>=3?[[.08,.38,1.3],[.93,.14,1.3],[.64,.5,1]]:[])];
 art+=`${clouds.map(([a,b,k])=>puff(a,b,k,daylight?.85:.45)).join("")}`;
 const X=n=>(n*w).toFixed(1), Y=n=>(ground+n*(h-ground)).toFixed(1);
 art+=`<path fill="${far}" d="M0 ${Y(.05)}C${X(.1)} ${Y(-.3)} ${X(.2)} ${Y(-.35)} ${X(.31)} ${Y(.05)}S${X(.5)} ${Y(-.18)} ${X(.63)} ${Y(-.3)}S${X(.86)} ${Y(.3)} ${w} ${Y(-.12)}V${h}H0Z"/>`+
   `<path fill="url(#n)" d="M0 ${Y(.55)}C${X(.18)} ${Y(.18)} ${X(.34)} ${Y(.25)} ${X(.52)} ${Y(.55)}S${X(.84)} ${Y(.2)} ${w} ${Y(.4)}V${h}H0Z"/>`;
 return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${w} ${h}" preserveAspectRatio="xMidYMax slice">${art}</svg>`;
}
const skyURL=svg=>'url("data:image/svg+xml,'+encodeURIComponent(svg)+'")';
const minimalSky=()=>journal.sky==="minimal";
// The minimal sky: a line-drawn sun that follows its path over a ridge. It rises on
// the left, is in the middle at noon and sinks on the right. At night, the moon does.
function skyLines(now,w,h,line,sun,u,faint=1){
 const {daylight,progress}=solar(now), ground=h*.82, left=w*.075, top=Math.max(u*17,h*.2);
 const x=left+progress*(w-2*left), y=ground-3*u-(ground-3*u-top)*Math.sin(progress*Math.PI);
 const path=Array.from({length:41},(_,i)=>(left+i/40*(w-2*left)).toFixed(1)+" "+(ground-3*u-(ground-3*u-top)*Math.sin(i/40*Math.PI)).toFixed(1)).join("L");
 const rays=Array.from({length:8},(_,i)=>`<path transform="rotate(${i*45})" d="M0 -12v-3"/>`).join("");
 const stars=[[.08,.25],[.23,.44],[.35,.13],[.67,.35],[.82,.18],[.91,.48]].map(([a,b])=>`<circle cx="${a*w}" cy="${b*h}" r="${.9*u}"/>`).join("");
 const ridge=[[0,1],[.17,.62],[.32,1],[.59,.5],[.68,.72],[.79,.6],[1,1]].map(([a,b])=>(a*w).toFixed(1)+" "+(ground-(1-b)*Math.min(h*.41,60)).toFixed(1)).join("L");
 return `<defs><radialGradient id="halo"><stop stop-color="${sun}" stop-opacity=".46"/><stop offset="1" stop-color="${sun}" stop-opacity="0"/></radialGradient></defs><g fill="none" opacity="${faint}" stroke="${line}" stroke-width="${1.15*u}" stroke-linecap="round" stroke-linejoin="round">
 <g fill="${line}" stroke="none">${daylight?"":stars}</g><path opacity=".34" stroke-dasharray="${2*u} ${4*u}" d="M${path}"/>
 <path opacity=".5" d="M${ridge}"/><path d="M0 ${ground}H${w}M${w*.41} ${ground+4*u}h${43*u}m${-34*u} ${4*u}h${22*u}"/></g>
 <g fill="none" opacity="${faint<1&&!daylight?.4:1}" stroke-linecap="round" transform="translate(${x.toFixed(1)} ${y.toFixed(1)}) scale(${u})" stroke="${sun}" stroke-width="1.6">${daylight?`<circle r="36" stroke="none" fill="url(#halo)"/><circle r="8" fill="${sun}"/>${rays}`:
   `<path fill="${sun}" stroke="none" d="M4 -12A12.65 12.65 0 1 0 12 4A12 12 0 0 1 4 -12Z"/>`}</g>`;
}
function minimalArt(now,w,h){
 const [top,upper,low,horizon]=skyTones(now), light=skyLight(now);
 return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${w} ${h}"><defs><linearGradient id="s" x2="0" y2="1"><stop stop-color="${top}"/><stop offset=".4" stop-color="${upper}"/><stop offset=".75" stop-color="${low}"/><stop offset="1" stop-color="${horizon}"/></linearGradient></defs>
 <rect width="${w}" height="${h}" fill="url(#s)"/><g opacity=".75">${skyLines(now,w,h,inkOn(now),light?"#ffe27a":solar(now).daylight?"#ffdc8f":"#dfe6ff",Math.max(1,Math.min(1.5,w/420)),.4)}</g></svg>`;
}
const skyStyles=()=>'<div class="segments skyStyles">'+[["real","Real sky"],["minimal","Minimal sun"]].map(([id,label])=>
 btn(label,"skyStyle",id,(minimalSky()?"minimal":"real")===id?"active":"")).join("")+"</div>";
// As a picture of its own. Inline, two on one page would share their gradients.
function panorama(now=new Date()){
 if(minimalSky())return `<svg class="landscape lines" viewBox="0 0 240 68" aria-hidden="true">${skyLines(now,240,68,"currentColor",skyLight(now)&&document.documentElement.classList.contains("living")?"#e89a00":"currentColor",1)}</svg>`;
 return `<i class="landscape" style='background-image:${skyURL(skyArt(now,330,98))}'></i>`;
}
function drawSky(){
 const hero=root.querySelector(".horizon");
 if(hero)hero.innerHTML=panorama();
 const output=root.querySelector(".scrub output");
 if(output){
   const {h,phase}=solar(new Date());
   output.textContent=pad(Math.floor(h))+":"+pad(Math.floor(h*60+0.001)%60)+" · "+stages[phase][0];
   if(previewHour===null){
     const slider=root.querySelector(".scrub input");
     slider.value=h;
     paintRange(slider);
   }
 }
 const temp=root.querySelector(".temperature");
 if(temp)temp.textContent=weather.report?degrees(weather.report.current.temperature_2m)+(weather.offline?" *":""):"Weather";
}
function weatherUpdate(snapshot){
 const changed=snapshot.city!==weather.city || snapshot.manual!==weather.manual;
 weather=snapshot;
 paint();drawSky();
 if(data.page==="weather"){
   const town=root.querySelector("#town");
   const focused=town===document.activeElement;
   const query=town.value, results=root.querySelector("#places").innerHTML;
   if(!changed && (focused||query)){
     render();
     const field=root.querySelector("#town");
     field.value=query;
     root.querySelector("#places").innerHTML=results;
     if(focused)field.focus();
   }else render();
 }
}
function weatherChoices({names}){
 const box=root.querySelector("#places");
 if(box)box.innerHTML=list(names).map((name,i)=>btn(esc(name),"city",i+1)).join("")||"No matching cities. Try another name.";
}
function weatherPage(){
 const {report:r,city,offline}=weather;
 const {phase,h}=solar(new Date());
 const c=r?.current,d=r?.daily;
 return `<div class="skypanel"><div><small>${esc(city||zoneName())}</small>
 <b>${c?degrees(c.temperature_2m)+"C":"—"}</b>${c?conditions(c.weather_code):"Choose a city"}</div>
 <div class="horizon">${panorama()}</div></div>
 ${c?`<div class="row readings"><span>Feels like ${degrees(c.apparent_temperature)}</span><span>Humidity ${Number(c.relative_humidity_2m)}%</span><span>Wind ${Number(c.wind_speed_10m)} km/h</span></div>
 <div class="outlook">${d.time.map((t,i)=>'<div><small>'+(i?fmt(date(t),false,{weekday:"short"}):"Today")+'</small><strong>'+degrees(d.temperature_2m_max[i])+' <em>'+degrees(d.temperature_2m_min[i])+'</em></strong>'+conditions(d.weather_code[i])+'</div>').join("")}</div>
 <div class="row"><span>${r.timezone!==zoneName()?"City time · ":""}Sunrise ${esc(d.sunrise[0]?.slice(11)||"")||"—"}　 Sunset ${esc(d.sunset[0]?.slice(11)||"")||"—"}</span><span>Open-Meteo · ${offline?"Offline · "+esc(c.time.slice(5,10))+" ":""}${esc(c.time.slice(11))}</span></div>`:offline?"Weather unavailable. Retry or search for a city.":"Loading forecast…"}
 <div class="scrub"><output>${pad(Math.floor(h))}:${pad(Math.floor(h*60+.001)%60)} · ${stages[phase][0]}</output><input aria-label="Preview sky by hour" type="range" min="0" max="23.99" step=".01" value="${solar(new Date()).h}">${btn("Live","live")}</div>
 ${data.private?"":skyStyles()}
 <div class="row"><input id="town" placeholder="Search city" maxlength="50" aria-label="Search city">${btn("Find","findCity")}${btn("Use time zone","city","auto")}${btn("Refresh","forecast")}</div><div id="places"></div>`;
}
function skyAction(action,value){
 if(action==="skyStyle"){
   // "theme" also turns Living sky on, from its tile in Colours.
   const [style,on]=value.split(" ");
   journal.sky=style;
   if(on){delete journal.colors;theme="sky";send("theme","sky")}
   saveJournal();paint();render();return true;
 }
 if(action==="live"){previewHour=null;paint();render();return true}
 if(action==="findCity"){
   const name=document.querySelector("#town").value.trim();
   if(name.length>=2){document.querySelector("#places").textContent="Searching…";send(action,name)}
   return true;
 }
 if(action==="city"||action==="forecast"){document.activeElement.blur();
   if(action==="city"){
     root.querySelector("#town").value="";
     root.querySelector("#places").textContent="Loading forecast…";
   }
   send(action,value);return true}
 return false;
}

// Draw on the surface itself so the artwork never captures clicks or moves
// with the entering controls.
let backdrop="";
function skyBackdrop(now){
 const w=Math.round(data.panel?.w??data.width??600), h=Math.round(data.panel?.h??data.height??440);
 const {daylight,h:hour}=solar(now), mark=[w,h,hour.toFixed(2),key(now),weather.report?.current?.weather_code,skyTones(now),minimalSky()].join();
 if(mark===backdrop)return;
 backdrop=mark;
 const style=document.documentElement.style, [top,upper,low]=skyTones(now);
 style.setProperty("--sky",skyURL((minimalSky()?minimalArt:skyArt)(now,w,h)));
 style.setProperty("--veil",Math.round(skyVeil(now)*100)+"%");style.setProperty("--sky-top",top);style.setProperty("--sky-mid",upper);style.setProperty("--sky-low",low);
 const rays=Array.from({length:8},(_,i)=>'<path transform="rotate('+i*45+' 16 16)" d="M16 2v3.6"/>').join("");
 const sun='<circle cx="16" cy="16" r="7.4" fill="#ffc531"/><g stroke="#ffc531" stroke-width="2.6" stroke-linecap="round">'+rays+'</g>';
 const moon='<circle cx="16" cy="16" r="11" fill="#8fa3d6" opacity=".3"/><path transform="translate(16 16)" fill="#f5f4ff" d="'+moonShape(moonAge(now),11)+'"/>';
 style.setProperty("--clock-sky",skyURL('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 32 32">'+(daylight?sun:moon)+'</svg>'));
}
