// The Pill joins its scripts into one page, so a name used in two files breaks
// every page. Checking the files one at a time cannot see that. The other tests in
// Node get the page from here. pill-ui/ui.json has the order of the files.
const fs=require("fs"),vm=require("vm"),path=require("path"),dir=path.join(__dirname,"../../pill-ui/");
const read=file=>fs.readFileSync(dir+file,"utf8"),ui=JSON.parse(read("ui.json")),order=ui.scripts;
const host={mac:{platform:"mac"},linux:{platform:"linux"}};
const script=(on=host.mac)=>"const HOST="+JSON.stringify(on)+";\n"+order.map(name=>{
  const text=read(name+".js"),part=ui.part[name];
  return part?text.slice(text.indexOf(part[0]),text.indexOf(part[1])):text;
}).join("\n");
const styles=(names=ui.styles)=>names.map(name=>read(name+".css")).join("\n")
  .replace(/@([\w-]+\.woff2)/g,(_,f)=>"data:font/woff2;base64,"+fs.readFileSync(dir+"fonts/"+f).toString("base64"));
module.exports={ui,order,script,styles,read};
if(require.main===module){
  new vm.Script(script(),{filename:"joined Pill scripts"});
  const page=fs.readdirSync(dir).filter(f=>f.endsWith(".js")).map(f=>f.slice(0,-3)).filter(f=>!order.includes(f));
  if(page.length)throw Error("Not in ui.json: "+page);
  const style=fs.readdirSync(dir).filter(f=>f.endsWith(".css")).map(f=>f.slice(0,-4)).filter(f=>!ui.styles.includes(f));
  if(style.length)throw Error("Not in ui.json: "+style);
  console.log("PASS · "+order.length+" scripts join into one page");
}
