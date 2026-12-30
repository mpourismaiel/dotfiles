// Writes one page with the shipped scripts and styles plus sample data.
// usage: node tests/layout/build.js <folder>
const fs=require("fs"),path=require("path");
const H=path.join(__dirname,"../../hammerspoon/"),out=process.argv[2],r=f=>fs.readFileSync(H+f,"utf8");
const css=["tokens.css","style.css","looks.css","worlds.css","bars.css","motion.css"].map(r).join("\n")
  .replace(/@([\w-]+\.woff2)/g,(_,f)=>"data:font/woff2;base64,"+fs.readFileSync(H+"fonts/"+f).toString("base64"));
const init=r("init.lua");
const order=[...init.match(/ipairs\(\{("sky"[^}]*)\}/)[1].matchAll(/"(\w+)"/g)].map(m=>m[1]);
const sizes={};
for(const [,name,w,h] of init.match(/local sizes = (\{[\s\S]*?\}\})/)[1].matchAll(/(\w+)=\{(\d+),(\d+)\}/g))sizes[name]=[+w,+h];
const themes=r("themes.js");sizes.worlds=JSON.parse(themes.match(/worldLooks=(\[.*?\])/)[1]);sizes.stage=+themes.match(/stageHeight=(\d+)/)[1];
const scripts=order.map(n=>n==="accounts"?r("accounts.js").match(/(function conferenceLink[\s\S]*?)function eventLink/)[1]:r(n+".js")).join("\n");
const fake=`const RD=Date,T0=+new RD("2026-12-26T"+(new URLSearchParams(location.search).get("hour")||"09")+":41:00")-RD.now();
Date=class extends RD{constructor(...a){a.length?super(...a):super(RD.now()+T0)}static now(){return RD.now()+T0}};
window.sent=[];window.webkit={messageHandlers:{pill:{postMessage(m){sent.push(m)}}}};const SIZES=${JSON.stringify(sizes)};`;
fs.writeFileSync(path.join(out,"pill.html"),'<!doctype html><meta charset=utf-8><style>'+css+
  '\nhtml{background:#7d8894 linear-gradient(160deg,#93a5b5,#5f6b78)}</style><body><main></main><script>'+
  fake+scripts+"\n"+fs.readFileSync(__dirname+"/sample.js","utf8")+"</script>");
const fonts=r("tokens.css").replace(/@([\w-]+\.woff2)/g,(_,f)=>"data:font/woff2;base64,"+fs.readFileSync(H+"fonts/"+f).toString("base64"));
fs.writeFileSync(path.join(out,"deck.html"),r("desktopbar.html").replace("@tokens",()=>fonts).replace("<script>","<script>window.sent=[];window.webkit={messageHandlers:{desktops:{postMessage(m){sent.push(m)}}}};")
  .replace("</"+"script>",()=>fs.readFileSync(__dirname+"/deck.js","utf8")+"</"+"script>"));
fs.writeFileSync(path.join(out,"alerts.html"),r("overlay.html").replace("@tokens",()=>fonts).replace("<script>","<script>window.webkit={messageHandlers:{overlay:{postMessage(){}}}};")
  .replace("</"+"script>",()=>fs.readFileSync(__dirname+"/alerts.js","utf8")+"</"+"script>"));
for(const n of ["measure","contrast"])fs.writeFileSync(path.join(out,n+".html"),"<!doctype html><meta charset=utf-8><body><script>"+fs.readFileSync(__dirname+"/"+n+".js","utf8")+"</script>");
fs.writeFileSync(path.join(out,"sheet.html"),`<!doctype html><meta charset=utf-8><style>body{margin:0;background:#444;display:grid;gap:6px;font:12px sans-serif;color:#fff}iframe{border:0;width:100%;display:block}</style><body><script>
const p=new URLSearchParams(location.search);document.body.style.gridTemplateColumns="repeat("+(p.get("c")||2)+",1fr)";
p.getAll("u").forEach(u=>{const d=document.createElement("div");d.textContent=u;const f=document.createElement("iframe");f.src=(u.startsWith("deck")?"deck":u.startsWith("alerts")?"alerts":"pill")+".html?"+u;f.style.height=(p.get("h")||620)+"px";d.append(f);document.body.append(d)})</script>`);
