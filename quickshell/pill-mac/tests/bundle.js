// The Pill joins its scripts into one page, so a name used in two files breaks
// every page. Checking the files one at a time cannot see that.
const fs=require("fs"),vm=require("vm"),dir=__dirname+"/../hammerspoon/";
const order=[...fs.readFileSync(dir+"init.lua","utf8").match(/ipairs\(\{("sky"[^}]*)\}/)[1].matchAll(/"(\w+)"/g)].map(m=>m[1]);
const script=order.map(name=>{
  const text=fs.readFileSync(dir+name+".js","utf8");
  return name==="accounts"?text.match(/(function conferenceLink[\s\S]*?)function eventLink/)[1]:text;
}).join("\n");
module.exports={order,script}; // untrusted.js draws with the same page.
if(require.main===module){
  new vm.Script(script,{filename:"joined Pill scripts"});
  const page=fs.readdirSync(dir).filter(f=>f.endsWith(".js")).map(f=>f.slice(0,-3)).filter(f=>!order.includes(f));
  if(page.length)throw Error("Not loaded by init.lua: "+page);
  console.log("PASS · "+order.length+" scripts join into one page");
}
