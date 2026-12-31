// Closed bars drawn as one object that goes into the notch on the left and comes
// out on the right. Coordinates are a 620 x 37 strip with the notch at 217.5 to
// 402.5; anything below 37 hangs under the notch. Every drawing is original.
// left, right and under return SVG for a state: {battery, alerts, soon, near, hidden}.
// near goes from 0 to 1 over the last ten minutes before a meeting.
const NOTCH=[217.5,402.5];
const blend=(id,stops,across)=>'<linearGradient id="'+id+'" x2="'+(across?1:0)+'" y2="'+(across?0:1)+'">'+stops.map(([at,color,alpha=1])=>
  '<stop offset="'+at+'" stop-color="'+color+'" stop-opacity="'+alpha+'"/>').join("")+'</linearGradient>';
const soften=(id,n)=>'<filter id="'+id+'" x="-60%" y="-200%" width="220%" height="500%"><feGaussianBlur stdDeviation="'+n+'"/></filter>';
const outline=(id,color,r)=>'<filter id="'+id+'" x="-30%" y="-30%" width="160%" height="160%"><feMorphology in="SourceAlpha" operator="dilate" radius="'+r+'" result="d"/><feFlood flood-color="'+color+
  '"/><feComposite in2="d" operator="in"/><feMerge><feMergeNode/><feMergeNode in="SourceGraphic"/></feMerge></filter>';
const ragged=(id,fx,fy,n,seed)=>'<filter id="'+id+'" x="-10%" y="-40%" width="120%" height="180%"><feTurbulence type="fractalNoise" baseFrequency="'+fx+' '+fy+'" numOctaves="3" seed="'+seed+
  '"/><feDisplacementMap in="SourceGraphic" scale="'+n+'" xChannelSelector="R" yChannelSelector="G"/></filter>';
const stroke=(d,w,color,more="")=>'<path d="'+d+'" fill="none" stroke="'+color+'" stroke-width="'+w+'" stroke-linecap="round" stroke-linejoin="round" '+more+'/>';
const each=(n,f)=>Array.from({length:Math.max(0,n)},(_,i)=>f(i)).join("");
function lightning(from,to,y,size,seed){
  let d="M"+from+" "+y;
  for(let x=from+7;x<to;x+=7){seed=(seed*73+41)%101;d+="L"+x+" "+Math.max(1,Math.min(36,y+(seed/50-1)*size)).toFixed(1)}
  d+="L"+to+" "+y;
  return stroke(d,3,"#5f7dff",'opacity=".45"')+stroke(d,1,"#f2f5ff");
}
// One raw slab of iron from from to to, with bevelled edges. The tip is optional.
function iron(p,from,to,tip,near=0){
  const e=8.5,shoulder=tip?to-30:to,end=y=>tip?"L"+to+" 18.5L"+shoulder+" "+y:"V"+y;
  const outer="M"+from+" 0H"+shoulder+end(37)+"H"+from+"z", inner="M"+from+" "+e+"H"+(tip?shoulder-3.5:to)+(tip?"L"+(to-14)+" 18.5L"+(shoulder-3.5)+" "+(37-e):"V"+(37-e))+"H"+from+"z";
  const n=to-from, red=n*near;
  return '<defs>'+blend(p+"i",[[0,"#26282b"],[.45,"#1b1c1f"],[1,"#101113"]])+blend(p+"t",[[0,"#d3d7da"],[1,"#7c8288"]])+blend(p+"u",[[0,"#5d6268"],[1,"#b9bec2"]])+
    blend(p+"r",[[0,"#a3140f",0],[.35,"#b5170f"],[1,"#8e0f0b"]],true)+'<clipPath id="'+p+'c"><path d="'+outer+'"/></clipPath></defs><g clip-path="url(#'+p+'c)">'+
    '<path d="'+outer+'" fill="url(#'+p+'t)"/><path d="M'+from+' 18.5H'+to+'V37H'+from+'z" fill="url(#'+p+'u)"/>'+
    (tip?'<path d="M'+shoulder+' 0L'+to+' 18.5H'+(to-14)+'L'+(shoulder-3.5)+' '+e+'z" fill="#eceff0"/><path d="M'+shoulder+' 37L'+to+' 18.5H'+(to-14)+'L'+(shoulder-3.5)+' '+(37-e)+'z" fill="#8f959b"/>':"")+
    each(Math.floor(n/9),i=>'<path d="M'+(from+i*9+i*17%6)+' '+(i%2?1:36)+'l'+(-2-i%3)+' '+(i%2?5.5:-5.5)+'" stroke="'+(i%4?"#fff":"#33363a")+'" stroke-width=".8" opacity=".32"/>')+
    (near?'<rect x="'+(to-red)+'" width="'+red+'" height="37" fill="url(#'+p+'r)" opacity=".9"/>':"")+
    '<path d="'+inner+'" fill="url(#'+p+'i)" stroke="#0a0b0c"/>'+
    each(Math.floor(n/7),i=>{const x=from+4+i*7+i*31%5,y=e+2+i*47%18;return i%3?'<circle cx="'+x+'" cy="'+y+'" r="'+(.5+i%4*.25)+'" opacity=".45"/>':'<path d="M'+x+' '+y+'l'+(10+i*13%16)+' '+(i%5-2)+'" stroke="#8d9196" stroke-width=".7" opacity=".38"/>'})+
    '<rect class="glint" x="'+(from-40)+'" y="-6" width="20" height="50" fill="#fff" opacity="0"/></g>';
}
function hilt(at){
  const g=at+9,c=g+58;
  return '<path d="M'+at+' 11.5h9v14h-9l-2-3v-8z" fill="#2c2e32" stroke="#777c82"/><path d="M'+(g+6)+' 25q-5 5-3 10l4 1q-2-6 4-10z" fill="#cfc4b0" stroke="#6d6150" stroke-width=".7"/>'+
    each(7,i=>'<path d="M'+(g+i*7)+' '+(12.2+i%2*.7)+'l9-.9 1.5 '+(13.6-i%2)+'-9 1.2z" fill="'+["#d9cfbd","#c4b8a3","#cfc4b0"][i%3]+'" stroke="#6d6150" stroke-width=".7"/>')+
    '<path d="M'+(g+51)+' 6h7v25h-7z" fill="#34373b" stroke="#858a90"/><path d="M'+c+' 1.5h20l5 5v24l-5 5h-20z" fill="#2a2c30" stroke="#8a8f95"/>'+
    [8,18.5,29].map(y=>'<circle cx="'+(c+11)+'" cy="'+y+'" r="2.5" fill="#6c7177" stroke="#0e0f10" stroke-width=".9"/>').join("");
}
const wheel=(x,y,r,rim)=>'<circle cx="'+x+'" cy="'+y+'" r="'+r+'" fill="#15171a"/><circle cx="'+x+'" cy="'+y+'" r="'+(r-3)+'" fill="none" stroke="'+rim+'" stroke-width="1.5"/><circle cx="'+x+'" cy="'+y+'" r="7" fill="#8d959d"/>'+
  [0,60,120].map(a=>'<path d="M'+(x-6)+' '+y+'h12" stroke="#15171a" stroke-width="1.6" transform="rotate('+a+' '+x+' '+y+')"/>').join("")+'<circle cx="'+x+'" cy="'+y+'" r="2.2" fill="#15171a"/>';
// The notch grown sideways in plain black, so its edge disappears.
const ear=(from,to)=>from<to?'<path d="M'+(from-8)+' 0Q'+from+' 0 '+from+' 8V25a12 12 0 0 0 12 12H'+to+'V0z"/>':'<path d="M'+(from+8)+' 0Q'+from+' 0 '+from+' 8V25a12 12 0 0 1-12 12H'+to+'V0z"/>';
const inkBody="M92 0C112 2 116 14 124 24C128 32 134 34 138 46C141 58 147 58 148 46C149 38 158 36 166 37C176 38 176 52 180 66C183 76 189 75 190 64C191 48 200 40 214 42C226 45 228 56 234 72C246 104 276 118 310 118C344 118 374 104 386 72C392 56 394 45 406 42C420 40 427 46 429 56C431 68 437 68 438 56C440 42 446 37 456 37C468 36 470 40 473 52C476 64 482 62 483 50C485 36 494 32 500 22C506 12 512 2 530 0z";
const holeDisc=(p,s)=>'<defs>'+soften(p+"b",7)+blend(p+"d",[[0,"#ff5a1f",0],[.18,"#ff7a2a"],[.4,"#ffd9a0"],[.5,"#fff"],[.6,"#ffd9a0"],[.82,"#ff7a2a"],[1,"#ff5a1f",0]],true)+ragged(p+"w",.012,.5,5,2)+'</defs>'+
  '<g opacity="'+(.8+.2*s.near)+'"><ellipse cx="310" cy="20" rx="285" ry="'+(17+8*s.near)+'" fill="url(#'+p+'d)" filter="url(#'+p+'b)"/><g filter="url(#'+p+'w)">'+
  [-13,-10,-7,-4.5,-2,0,2.5,5,8,11,14].map((y,i)=>'<ellipse cx="310" cy="'+(19+y*.7)+'" rx="'+(280-Math.abs(y)*11)+'" ry="'+(2.2-i%3*.6)+'" fill="url(#'+p+'d)"/>').join("")+'</g></g>';
const holeRing=(p,s)=>'<defs>'+soften(p+"f",7)+soften(p+"g",2)+soften(p+"h",.7)+'</defs>'+
  [["M200 -9V28Q200 56 232 56H388Q420 56 420 28V-9",15+7*s.near,"f",.8,"#ff6a1f"],["M206 -9V27Q206 49 232 49H388Q414 49 414 27V-9",7+3*s.near,"g",1,"#ffb056"],["M212 -9V26Q212 43 230 43H390Q408 43 408 26V-9",2.4,"h",1,"#fff6e4"]]
    .map(([d,w,f,o,color])=>'<path d="'+d+'" fill="none" stroke="'+color+'" stroke-width="'+w+'" opacity="'+o+'" filter="url(#'+p+f+')"/>').join("");
function slinger(suit,accent,plain){
  const c=color=>plain?suit:color;
  return stroke("M306 84L289 74L304 60",7,c("#171923"))+stroke("M314 84L332 75L316 60",7,c("#20232f"))+stroke("M305 60l3-6",5,accent)+stroke("M315 60l-3-6",5,accent)+
    '<path d="M302 82Q310 76 318 82L321 101Q310 109 299 101z" fill="'+suit+'"/>'+stroke("M301 101L288 92L304 77",5,c("#171923"))+stroke("M304 77l4-3",4.6,accent)+
    stroke("M319 101L334 108L345 99",5,c("#20232f"))+stroke("M345 99l5-4M345 99l6 1",2,accent)+'<path d="M299.5 112C299 102 321 102 320.5 112C320 122 315 128 310 128S300 122 299.5 112z" fill="'+c("#0d0e15")+'"/>'+
    (plain?"":'<path d="M297 109C298 98 322 98 323 109C318 104 302 104 297 109z" fill="#ff2f62"/><path d="M301.5 119C302 114 306 112 308.7 111.5C309 116 306.5 119.5 301.5 119zM318.5 119C318 114 314 112 311.3 111.5C311 116 313.5 119.5 318.5 119z" fill="#fff"/>'+
      '<path d="M310 84L304 92M310 84L316 92M310 84V101M305 90Q310 94 315 90M302 97Q310 102 318 97M292 76l7 5M296 69l6 5M328 77l-7 5M324 69l-6 5" stroke="#ff2f62" fill="none"/>');
}
// side: how far it reaches from the notch. at: where the time and the note sit.
// bare: where the time sits, in percent of its side, when there is no camera and the
// object is that much shorter. deep: how far it hangs below the bar. text: [family, size, colour, weight] of each label.
const objects={
  sword:{at:[177,478],text:[["Pirata",19,"#efe6da"],["Pirata",19,"#efe6da"]],alert:"#ff9d92",deep:30,
    left:p=>iron(p,136,217.5)+hilt(42),right:(p,s)=>iron(p,402.5,606,true,s.near)},
  lightblade:{at:[140,452],bare:33,text:[["ShareTech",15,"#8cc6ff"],["Chakra",12.5,"#0f2f58",700]],alert:"#a3121f",
    left:p=>'<defs>'+blend(p+"a",[[0,"#5b636c"],[.3,"#e3e8ec"],[.55,"#8c959d"],[1,"#3a4047"]])+'</defs><rect x="84" y="6" width="134" height="25" rx="4" fill="url(#'+p+'a)"/>'+
      each(5,i=>'<rect x="'+(92+i*8)+'" y="6" width="4" height="25" fill="#1c2024"/>')+'<rect x="136" y="9" width="56" height="19" rx="3" fill="#0d1013"/><circle cx="203" cy="18.5" r="4" fill="#e2382d"/><path d="M212 2h8v33h-8z" fill="#9aa3ab"/>',
    // The blade is the battery. It keeps enough length to hold the note.
    right:(p,s)=>{const w=104+82*s.battery/100,[glow,edge]=s.battery<20?["#ff2a2a","#ff9d94"]:["#2f8dff","#8cc6ff"];
      return '<defs>'+soften(p+"b",5)+'</defs><g class="blade"><rect x="394" y="8" width="'+(w+5)+'" height="21" rx="10" fill="'+glow+'" filter="url(#'+p+'b)"/><rect x="394" y="8" width="'+(w+5)+'" height="21" rx="10" fill="'+edge+'"/><rect x="394" y="10.5" width="'+(w+2)+'" height="16" rx="8" fill="#fff"/></g>'}},
  racer:{at:[185,452],text:[["Saira",16,"#fff",700],["Saira",14.5,"#fff",700]],drop:[.5,3.5],
    left:(p,s)=>'<path d="M80 3h30v7H92l-4 17h-6z" fill="#c21a24"/><path d="M96 26C130 24 160 6 218 4V32H100z" fill="#c21a24"/><path d="M150 14C170 8 190 6 218 5" stroke="#fff" stroke-width="2" fill="none"/>'+wheel(136,21,15.5,"#ffd23a")+
      '<circle class="'+(s.near?"beacon":"")+'" cx="81" cy="28" r="'+(s.near?4:2.8)+'" fill="#ff5a4d"/>',
    right:()=>'<path d="M402 7C450 8 520 19 586 29V33H402z" fill="#c21a24"/><path d="M402 9C450 11 500 18 540 24" stroke="#fff" stroke-width="1.6" fill="none"/><path d="M566 28h34v7h-34z" fill="#20242a"/><path d="M590 20h8v14h-8z" fill="#c21a24"/>'+wheel(526,21,15.5,"#ffd23a")},
  koobideh:{pill:"right",at:[55,437],text:[["Rye",14,"#ffeccb"],["Rye",12,"#ffeccb"]],
    left:p=>'<defs>'+blend(p+"s",[[0,"#f3f5f6"],[.5,"#aeb5ba"],[1,"#7d858b"]])+blend(p+"m",[[0,"#a4633a"],[.5,"#7a4224"],[1,"#512813"]])+'</defs><path d="M90 12H218V25H90z" fill="url(#'+p+'s)"/><rect x="15" y="8" width="83" height="21" rx="9" fill="#74431d"/><path d="M25 11h63" stroke="#c08a50" stroke-width="1.5"/>'+
      '<path d="M114 4c8-4 14 0 20 0s14-3 28-2 16 2 26 1 18-2 30-1V35c-14 2-22-1-32 0s-18 1-28 0-14 2-22 1-16 1-22-3c-6-6-6-23 0-29z" fill="url(#'+p+'m)"/>'+[126,142,159,176,192,208].map(x=>stroke("M"+x+" 6l-5 25",3,"#34170a",'opacity=".6"')).join(""),
    right:(p,s)=>'<defs>'+blend(p+"s",[[0,"#f3f5f6"],[.5,"#aeb5ba"],[1,"#7d858b"]])+blend(p+"m",[[0,"#8a4f2c"],[.5,"#6b381d"],[1,"#4a2411"]])+'</defs><path d="M402 12H590l16 6.5-16 6.5H402z" fill="url(#'+p+'s)"/>'+
      '<path d="M402 2c18-1 28 3 40 1s22-2 28 3c5 6 5 19 0 25-7 6-18 2-28 3s-24 2-40 1z" fill="url(#'+p+'m)"/>'+
      each(Math.min(3,s.alerts),i=>'<circle cx="'+(488+i*30)+'" cy="18.5" r="14" fill="#d8392b"/>'+stroke("M"+(478+i*30)+" 12q10-7 20 0",2.5,"#ff8a6a")+stroke("M"+(482+i*30)+" 25l12-3",2.5,"#5a130c"))},
  slinger:{at:[176,446],text:[["Inter",14,"#fff",600],["Inter",13,"#fff",600]],alert:"#ff6b90",deep:97,
    left:()=>ear(132,218)+webbing(1),right:()=>ear(488,402)+webbing(-1),
    under:()=>webbing(1)+webbing(-1),
    moving:p=>'<defs>'+outline(p+"o","#ff3d6e",.55)+blend(p+"a",[[0,"#20222e"],[1,"#0b0c12"]])+'</defs>'+stroke("M310 30V74",1.2,"#fff")+
      '<g opacity=".7" transform="translate(-1.8,0)">'+slinger("#00e5ff","#00e5ff",true)+'</g><g opacity=".7" transform="translate(1.8,.6)">'+slinger("#ff1f5a","#ff1f5a",true)+'</g><g filter="url(#'+p+'o)">'+slinger("url(#"+p+"a)","#ff2f62")+'</g>'},
  ink:{at:[168,452],text:[["Inter",15,"#fff",600],["Inter",14,"#fff",600]],alert:"#ffc2cd",deep:83,
    left:()=>'<path d="'+inkBody+'"/>'+stroke("M127 26q6 4 10 14",1,"#8fa7ff",'opacity=".5"'),right:()=>'<path d="'+inkBody+'"/>'+stroke("M493 26q-7 4-9 13",1,"#8fa7ff",'opacity=".5"'),
    // Eyes close in private and for a blink. They turn red for alerts. The mouth opens for a meeting.
    under:(p,s,blink)=>{const shut=blink||s.hidden,drop=s.near?1.12:1;let up="",down="";
      for(let i=0;i<13;i++){const x=260+i*7.7,y=78.5+6.5*(1-((x-306)/54)**2);up+="M"+x+" "+y+"l3.9 "+(i%2?8:11)+"l3.8-"+(i%2?7.8:10.8)+"z"}
      for(let i=0;i<10;i++){const x=273+i*7.4,y=108-9*((x-306)/40)**2;down+="M"+x+" "+y+"l3.7-"+(i%2?6:8)+"l3.7 "+(i%2?6:8)+"z"}
      return '<defs>'+blend(p+"e",s.alerts?[[0,"#fff"],[1,"#ff5d78"]]:[[0,"#fff"],[1,"#c9d4ea"]])+blend(p+"l",[[0,"#8fa7ff",0],[.5,"#8fa7ff",.55],[1,"#8fa7ff",0]],true)+'</defs><path d="'+inkBody+'"/><circle cx="185" cy="87" r="3"/><circle cx="434" cy="78" r="2.4"/><circle cx="143" cy="68" r="2"/>'+
        '<path d="M238 74C250 103 278 114.5 310 114.5S370 103 382 74" fill="none" stroke="url(#'+p+'l)" stroke-width="1.6"/>'+
        (shut?stroke("M254 56Q276 66 298 63M366 56Q344 66 322 63",2.4,"#c9d4ea"):'<path d="M300 66C288 66 262 62 250 44C262 46 270 42 280 46C292 50 299 57 300 66zM320 66C332 66 358 62 370 44C358 46 350 42 340 46C328 50 321 57 320 66z" fill="url(#'+p+'e)"/>')+
        (s.hidden?stroke("M282 90Q310 98 338 90",2.4,"#c9d4ea"):'<g transform="translate(310,84) scale('+drop+','+(s.near?1.08:1)+') translate(-310,-84)"><path d="M256 78Q310 92 364 78Q352 108 310 109Q268 108 256 78z" fill="#5b0a1c"/><path d="M290 103q20-9 42-1q-10 7-22 7t-20-6z" fill="#e8395c"/><path d="'+up+'" fill="#fff"/><path d="'+down+'" fill="#dfe6f5"/></g>')}},
  blackhole:{at:[150,470],text:[["Inter",13.5,"#fff",600],["Inter",13.5,"#fff",600]],alert:"#ffc48f",pill:true,deep:40,
    left:(p,s)=>holeDisc(p,s)+holeRing(p,s),right:(p,s)=>holeDisc(p,s)+holeRing(p,s),under:(p,s)=>holeRing(p,s)},
  blast:{at:[170,480],text:[["Inter",13.5,"#fff",600],["Chakra",16,"#023a63",700]],pill:"left",
    left:p=>'<defs>'+soften(p+"b",5)+soften(p+"g",2)+ragged(p+"w",.05,.09,8,8)+outline(p+"o","#8fe9ff",.6)+'</defs><path d="M150 12H226V27H150z" fill="#19a8ff" filter="url(#'+p+'b)"/><circle cx="150" cy="19" r="13" fill="#39c6ff" filter="url(#'+p+'b)"/>'+
      '<g class="beam" filter="url(#'+p+'w)"><path d="M146 12H236V28H146z" fill="#2fb9ff"/><path d="M146 15.5H236V24H146z" fill="#eafcff"/></g><circle cx="150" cy="19" r="9" fill="#fff" filter="url(#'+p+'g)"/>'+
      '<g transform="translate(150,19) scale(.52) translate(-140,-16)"><g filter="url(#'+p+'o)">'+stroke("M106 35L92 46L78 51",8.5,"#141b33")+stroke("M78 51l-6 2",6,"#ff7a3c")+stroke("M110 35L124 43L122 52",8.5,"#1e2747")+stroke("M122 52l8 1",6,"#ff7a3c")+
      '<path d="M98 12Q110 7 119 13L116 38H100z" fill="#1e2747"/><path d="M99 33H117V38H99zM100 34L88 42L92 34zM99 11L108 11L106 19L98 18zM112 11L120 11L121 18L114 19z" fill="#ff7a3c"/>'+stroke("M103 15L120 22L138 23",6,"#d79c78")+stroke("M116 14L128 15L140 15",6,"#e9b48f")+
      '<circle cx="112" cy="4" r="7" fill="#e9b48f"/><path d="M104 8L92 8L101 3L88 -2L102 -2L94 -10L107 -6L108 -14L114 -6L123 -9L118 -1L116 2L110 1z" fill="#f4f8ff"/></g></g>',
    right:(p,s)=>{const r=s.near*3;return '<defs>'+soften(p+"b",5)+ragged(p+"w",.05,.09,8,8)+'</defs><path d="M390 6L560 4C590 6 604 12 604 18.5S590 32 560 33L390 31z" fill="#19a8ff" filter="url(#'+p+'b)"/><g class="beam" filter="url(#'+p+'w)">'+
      '<path d="M384 '+(8-r)+'C450 '+(5-r)+' 520 '+(3-r/2)+' 562 5C590 8 602 13 602 18.5S590 30 562 33C520 '+(35+r/2)+' 450 '+(33+r)+' 384 '+(30+r)+'z" fill="#2fb9ff"/><path d="M384 '+(12-r)+'C450 '+(9-r)+' 520 '+(7-r)+' 556 9.5C580 12 590 15 590 18.5S580 26 556 28.5C520 '+(31+r)+' 450 '+(29+r)+' 384 '+(26+r)+'z" fill="#eafcff"/></g>'}},
  katana:{at:[186,433],text:[["Chakra",16,"#fff",700],["Chakra",14.5,"#c6d0ff",700]],
    left:(p,s)=>'<defs>'+blend(p+"h",[[0,"#2b2350"],[1,"#0d0a1e"]])+'</defs>'+'<path d="M140 0H218V37H152a12 12 0 0 1-12-12z"/>'+stroke("M150 34H218",.8,"#5a48b8")+'<path d="M136 3h7v31h-7z" fill="#d8b76a"/>'+
      '<ellipse cx="130" cy="18.5" rx="5" ry="17.5" fill="#1a1630" stroke="#d8b76a" stroke-width="1.6"/><path d="M34 13Q80 9 126 12V25Q80 23 36 27Q30 20 34 13z" fill="url(#'+p+'h)" stroke="#6a57d6" stroke-width=".8"/>'+
      [44,57,70,83,96,109].map(x=>'<path d="M'+x+' 12l6.5 6.5-6.5 6.5-6.5-6.5z" fill="#efe9ff"/>'+stroke("M"+(x+6.5)+" 11.5l-13 14M"+(x-6.5)+" 11.5l13 14",2.2,"#0d0a1e")).join("")+'<path d="M30 12h7v15h-7q-4-7 0-15z" fill="#d8b76a"/><g class="zap">'+lightning(144,217,32.5,2.5,19)+'</g>',
    right:(p,s)=>'<defs>'+soften(p+"b",3.5)+blend(p+"s",[[0,"#f7fbff"],[.42,"#a9bdd6"],[.46,"#e9f3ff"],[.7,"#8fa4c4"],[1,"#fff"]])+'</defs><path d="M402 0H474V25a12 12 0 0 1-12 12H402z"/>'+stroke("M402 34H464",.8,"#5a48b8")+'<path d="M471 3h6v31h-6z" fill="#d8b76a"/>'+
      '<path d="M477 10C520 9 570 7 612 0C604 14 588 21 566 23C536 26 506 27 477 27z" fill="#6f8bff" filter="url(#'+p+'b)" opacity=".9"/><path d="M477 11C520 10.5 570 8 612 1C604 14 588 20 566 22C536 25 506 26 477 26z" fill="url(#'+p+'s)"/>'+
      stroke("M477 21q6-4 12-.5t12-.5 12-.5 12-1 12-1 12-1.5 12-2 12-3 12-5",1.5,"#fff")+'<g class="zap">'+lightning(470,606,14,11,7)+each(Math.min(4,s.alerts+(s.near?2:0)),i=>lightning(480+i*13,560+i*14,[24,9,30,5][i],7,33+i*24))+'</g>'}
};
objects.nichirin={...objects.katana,text:[["Chakra",16,"#fff",700],["Chakra",14.5,"#ffe9dc",700]]};
function webbing(side){
  const d=stroke("M132 30Q112 34 100 20M136 35Q118 52 96 46M146 37Q140 60 118 66M132 30Q122 40 136 35M116 32Q116 46 127 47M104 26Q102 48 124 60",.8,"#fff",'opacity=".75"');
  return side>0?d:'<g transform="translate(620,0) scale(-1,1)">'+d+'</g>';
}
function objectState(){
  const soon=data.private?null:nextMeeting(), charge=data.battery?.level;
  // Steps of five, rounded down so 19% already counts as under 20%.
  return {battery:Math.floor((charge??100)/5)*5,alerts:data.private?0:alerts.length,near:soon==null?0:(11-soon)/11,hidden:!!data.private};
}
// The time and the note are the same two buttons every closed bar has.
function objectBar(id,n){
  const o=objects[id], s=objectState(), reach=bars[id].closed[0], words=noteWords(n);
  const part=(side,label,cls)=>{
    const i=side==="left"?0:1, from=i?NOTCH[1]:NOTCH[0]-reach, [family,size,color,weight=400]=o.text[i];
    const ink=i&&s.alerts&&!n.urgent&&o.alert||color, dark=o.pill===true||o.pill===side;
    return openKey((Forge.ready()?"":'<svg class="art" viewBox="'+from+' 0 '+reach+' 37" preserveAspectRatio="none" aria-hidden="true">'+o[side]("dock"+i,s)+'</svg>')+'<span class="says'+(dark?" dark":"")+'" style="left:'+(!i&&o.bare&&!data.dock.camera?o.bare:(o.at[i]-from)/reach*100).toFixed(2)+
      '%;top:'+(50+(o.drop?.[i]||0)*2.7)+'%;color:'+ink+';font:'+weight+' calc('+size+'px*var(--unit))/1.35 '+family+'">'+label+'</span>',"object "+cls);
  };
  return wings(part("left",clock(),"clock"),part("right",words,"note"+n.urgent));
}
const noteWords=n=>data.private?"Private":data.focus?.kind?"Focus":n.soon!=null?(n.soon?n.soon+" min":"Now"):
  alerts.length?alerts.length+(alerts.length===1?" alert":" alerts"):n.text;
const objectBars=Object.fromEntries(Object.keys(objects).map(id=>[id,n=>objectBar(id,n)]));
// The part under the notch. The sides scale with the bar; the middle does not.
function hanging(id,layer,s,p,unit,cam,blink){
  const o=objects[id], reach=bars[id].closed[0], side=reach*unit, h=o.deep, art=o[layer]?.(p,s,blink);
  if(!art)return "";
  const cut=(x,w,from,span)=>'<svg x="'+x+'" width="'+w+'" height="'+h+'" viewBox="'+from+' 37 '+span+' '+h+'" preserveAspectRatio="none">'+art+'</svg>';
  return '<svg xmlns="http://www.w3.org/2000/svg" width="'+(side*2+cam)+'" height="'+h+'">'+(layer==="moving"?cut(side,cam,NOTCH[0],185):cut(0,side,NOTCH[0]-reach,reach)+cut(side,cam,NOTCH[0],185)+cut(side+cam,side,NOTCH[1],reach))+'</svg>';
}
// Alerts are hidden in private, so showing them again is not a new alert.
const alertsSeen=()=>data.private?1/0:alerts.length;
// A Mac shows that part in a layer of its own that lets clicks through, so Lua gets
// pictures. A host that asks for regions lets clicks through here, so the page shows it.
let hangMark="", hangSeen=1/0, hangBox=null;
function hangOut(v){
  if(!HOST.regions){if(v)send(v.id?"hang":"hangMove",v.id?v:undefined);return}
  if(!v){if(hangBox){hangBox.remove();hangBox=null;send("hang",{h:0})}return}
  if(v.id){
    const old=hangBox;
    hangBox=document.createElement("div");hangBox.id="hang";
    hangBox.style.cssText="top:"+data.dock.h+"px;width:"+v.w+"px;height:"+v.h+"px";
    for(const src of [v.still,v.moving])if(src){const i=new Image();i.alt="";i.src=pic(src);hangBox.append(i)}
    old?.remove();document.body.append(hangBox);send("hang",{h:v.h});
  }
  if(v.landed&&hangBox&&!reduced.matches&&hangBox.children[1]){
    const swing=Array.from({length:25},(_,i)=>({transform:"rotate("+(13*Math.exp(-.15*i)*Math.sin(i*.65)).toFixed(2)+"deg)"}));
    hangBox.children[1].animate(swing,{duration:2400});
  }
}
async function drawHanging(){
  const id=data.bar, rest=data.layout==="capsules"&&data.page==="idle", deep=rest&&objects[id]?.deep;
  const landed=alerts.length>hangSeen;
  hangSeen=alertsSeen();
  // Lua drops a picture that arrives while a page is open, so draw again after it.
  if(!deep){hangMark="";hangOut(null);return}
  const s=objectState(), unit=data.dock.h/37, cam=data.dock.camera;
  const mark=JSON.stringify([id,s,unit,cam,reduced.matches]);
  if(mark===hangMark){if(landed&&!reduced.matches)hangOut({landed});return}
  hangMark=mark;
  const picture=svg=>svg?new Promise(done=>{
    const i=new Image(),c=document.createElement("canvas");
    i.onload=()=>{c.width=i.width*2;c.height=i.height*2;c.getContext("2d").drawImage(i,0,0,c.width,c.height);done(c.toDataURL())};
    i.onerror=()=>done("");i.src="data:image/svg+xml,"+encodeURIComponent(svg);
  }):"";
  if(Forge.ready()){
    // The same sums as paintDock, so that both pictures have the same middle.
    const w=bars[id].closed[0]*unit*2+cam,side=sideOf(w,unit),again=()=>{hangMark="";drawHanging()};
    const shot=more=>{const c=document.createElement("canvas");return forgeArt(id,{on:c,w,h:deep,cam,unit,dpr:2,top:37,reach:[side,side],t:4,state:s,again,...more})&&c.toDataURL()};
    const swings=id==="slinger", blinks=id==="ink"&&!s.hidden; // The web stays, the one on the thread moves.
    const still=shot(swings?{mode:1}:{}), moving=swings?shot({mode:2}):"", blink=blinks?shot({blink:true}):"";
    if(still&&moving!==false&&blink!==false&&mark===hangMark)hangOut({id,w,h:deep,still,moving,blink,calm:reduced.matches,landed});
    return;
  }
  const [still,moving,blink]=await Promise.all([picture(hanging(id,"under",s,"u",unit,cam)),picture(hanging(id,"moving",s,"m",unit,cam)),
    id==="ink"&&!s.hidden?picture(hanging(id,"under",s,"k",unit,cam,true)):""]);
  if(mark===hangMark)hangOut({id,w:bars[id].closed[0]*unit*2+cam,h:deep,still,moving,blink,calm:reduced.matches,landed});
}
function objectSketch(id){
  const s={battery:80,alerts:id==="koobideh"?3:0,near:0}, o=objects[id], p="s"+id;
  return '<svg class="barSketch real" viewBox="0 0 620 136" aria-hidden="true">'+o.left(p+0,s)+'<g>'+o.right(p+1,s)+'</g>'+(o.under?.(p+2,s)||"")+(o.moving?.(p+3,s)||"")+'<path class="camera" d="M217.5 0h185v26a11 11 0 0 1-11 11h-163a11 11 0 0 1-11-11z"/></svg>';
}
// The open form is the same thing, longer, with every key on it. edges: the
// room the hilt and the tip keep for themselves on each side.
const edges={sword:[102,38],lightblade:[60,26],racer:[70,84],koobideh:[100,112],slinger:[16,16],ink:[26,26],blackhole:[52,52],blast:[98,26],katana:[112,84],nichirin:[112,84]};
const openObject=id=>keys=>wings(keys.apps+keys.windows+keys.clock,keys.inbox+keys.later+keys.tray+keys.menu+keys.pin)
  .replace('class="wing"','class="wing" style="padding-left:calc('+edges[id][0]+'px*var(--unit))"').replace(/class="wing">(?!.*class="wing")/,'class="wing" style="padding-right:calc('+edges[id][1]+'px*var(--unit))">');
// Figures that the real materials light. They are plain colours here.
const fighter=()=>{ // Seen from the side: both hands forward, feet dug in, hair blown back.
  const O="#d9571c",D="#a33a10",B="#1d3a78",S="#e2a67c",T="#bd7e58",H="#0c0b0e";
  return stroke("M20 28L11 34L4 40",6.4,D)+stroke("M4 40l-3 1.5",4.2,B)+stroke("M25 28L33 33L31 40",7,O)+stroke("M31 40l5 .800",4.4,B)+
    '<path d="M13 12Q20 8 27 11L27 28Q20 31 14 28z" fill="'+O+'"/><path d="M19 10l6 0-2 8z" fill="'+B+'"/><path d="M13.5 24Q20 27 27 24V28Q20 31 13.5 28z" fill="'+B+'"/><path d="M14 27L5 33L9 26z" fill="'+B+'"/>'+
    stroke("M16 14L28 19L43 20",4.6,T)+stroke("M24 13L34 16L44 18",4.8,S)+stroke("M41 17.500l2.5 .500M40 20l3 .200",5.2,B)+'<path d="M43 14q6 1 6 4.500t-6 5l-2-4z" fill="'+S+'"/>'+
    '<path d="M18.5 4.500Q19 10.5 23.5 11Q27.5 10.5 27.5 5Q27 1 23 1Q19 1 18.5 4.500z" fill="'+S+'"/><path d="M24.5 5.400l2.6-.700M25.3 6.300v1" stroke="'+H+'" stroke-width=".700"/>'+
    '<path d="M27.5 4.200L24 3.400L22.5 6L20.5 5L19.5 8.500L15.5 9.500L17.5 6.500L10 8L15 4.200L7 2.600L14.5 1L10.5-3.500L17.5-1.200L18-6L21.5-1.600L25-5.500L25.2-1L29.5-1.500z" fill="'+H+'"/>';
};
const tarFace=(red,shut,quiet)=>{ // Red for alerts, eyes shut for a blink, and all closed in private.
  let up="",down="";const at=(x,k)=>k?73-15*((x-310)/52)**2+7:64-13*((x-310)/52)**2;
  for(let i=0;i<17;i++){const x=260+i*5.9,y=at(x+3,0),n=(i%3===1?13:9)-Math.abs(i-8)*.350;up+="M"+x+" "+(y-1)+"Q"+(x+2)+" "+(y+n*.600)+" "+(x+3.2+(i<8?-.600:.600))+" "+(y+n)+"Q"+(x+4.6)+" "+(y+n*.500)+" "+(x+6)+" "+(y-1)+"z"}
  for(let i=0;i<13;i++){const x=273+i*5.7,y=112-13*((x+3-310)/42)**2,n=(i%2?9:6);down+="M"+x+" "+(y+1)+"Q"+(x+2)+" "+(y-n*.500)+" "+(x+3)+" "+(y-n)+"Q"+(x+4.2)+" "+(y-n*.500)+" "+(x+5.7)+" "+(y+1)+"z"}
  return '<defs>'+blend("te",red?[[0,"#ffd9d2"],[.35,"#ff4a3c"],[1,"#b3070f"]]:[[0,"#ffffff"],[.6,"#e7ebf2"],[1,"#aeb6c6"]])+blend("tt",[[0,"#b98f62"],[.3,"#efe6cf"],[1,"#fffdf4"]])+blend("tl",[[0,"#ede2c8"],[1,"#a98256"]])+blend("tm",[[0,"#16010a"],[.6,"#5a0416"],[1,"#2a020c"]])+blend("tg",[[0,"#7c0f22"],[.5,"#d8384e"],[1,"#8d1429"]])+'</defs>'+
    (shut?stroke("M250 50Q274 62 297 59M370 50Q346 62 323 59",2.6,"#c3cad8"):'<path d="M297 60C286 61 262 57 246 38C258 42 266 39 276 43C289 48 295 53 297 60zM323 60C334 61 358 57 374 38C362 42 354 39 344 43C331 48 325 53 323 60z" fill="url(#te)"/>')+(quiet?stroke("M272 84Q310 98 348 84",2.6,"#c3cad8"):
    '<path d="M257 60Q310 76 363 60Q356 112 310 114Q264 112 257 60z" fill="url(#tm)"/><path d="M286 108Q292 88 312 90Q331 92 333 80Q343 96 328 106Q318 114 300 113z" fill="url(#tg)"/><path d="M296 106Q306 96 322 97" stroke="#6d0c1e" stroke-width="1.2" fill="none"/>'+
    '<path d="'+up+'" fill="url(#tt)"/><path d="'+down+'" fill="url(#tl)"/>');
};
const figures={
  slinger:{w:185,h:97,svg:'viewBox="217.5 37 185 97"><defs>'+blend("fa",[[0,"#3a3d50"],[1,"#181a24"]])+'</defs>'+stroke("M310 30V74",1.1,"#e8ecf5")+slinger("url(#fa)","#ff2347")+'</svg>'},
  ink:{w:185,h:83,look:(s,blink)=>(s.hidden?"hidden":s.alerts?"red":"white")+(blink?" blink":""),svg:(s,blink)=>'viewBox="217.5 37 185 83">'+tarFace(!!s.alerts,blink||s.hidden,s.hidden)+'</svg>'},
  blast:{w:58,h:43,svg:'viewBox="0 -7 58 50">'+fighter()+'</svg>'}
};
// Real materials behind the keys, in both forms. Without WebGL the flat drawings stay.
const forged=document.createElement("canvas");forged.className="forged";forged.hidden=true;document.body.prepend(forged);
const forgeId=bar=>({sword:"dragonslayer",nichirin:"katana"})[bar]||bar;
function forgeArt(bar,o){
  const id=forgeId(bar),f=figures[bar],s=o.state||objectState(),
    tex=f&&Forge.picture(bar+(f.look?" "+f.look(s,o.blink):""),f.look?f.svg(s,o.blink):f.svg,f.w,f.h,o.again||(()=>{}));
  if(f&&!tex)return false;
  return Forge.draw(o.on,{id,mode:bar==="nichirin"?1:0,hour:new Date().getHours(),state:s,tex,cam:HOST.camera===false?0:undefined,...o});
}
// What is left on each side of the middle 185 units.
const sideOf=(w,unit)=>(w/unit-185)/2;
let forgeTime=4;
function paintDock(){
  const bar=data.bar;if(!objects[bar]||dock.hidden)return;
  const s=data.dock,unit=s.h/37,side=sideOf(s.w,unit);
  forgeArt(bar,{on:forged,w:s.w,h:s.h,cam:s.camera,unit,reach:[side,side],open:data.page!=="idle",t:forgeTime,again:paintDock});
}
