// Deterministic checks for the live webview's sky model, without a network.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const vm = require("node:vm");
const ctx = vm.createContext({matchMedia:()=>({matches:false}),document:{documentElement:{classList:{contains:()=>false}}}});
const run = source => vm.runInContext(source,ctx);
for (const file of ["sky","themes"]) run(fs.readFileSync(__dirname+"/../hammerspoon/"+file+".js","utf8"));
run(`
 const now = new Date(2026,11,25,12);
 const key = () => "2026-12-25";
 weather.report={timezone:zoneName(),daily:{time:[key()],sunrise:[key()+"T07:12"],sunset:[key()+"T16:54"]}};
`);
for(const [hour,name,sun] of [[0,"Midnight",false],[2.9,"Midnight",false],[5,"Night",false],[6.7,"Dawn",false],[7.4,"Sunrise",true],[8.6,"Morning",true],
  [12,"Noon",true],[15.4,"Afternoon",true],[16.7,"Sunset",true],[17.4,"Dusk",false],[18.3,"Night",false],[23.9,"Midnight",false]]){
 run("previewHour="+hour);
 assert.equal(run("stages[solar(now).phase][0]"),name,hour+"h");
 assert.equal(run("solar(now).daylight"),sun);
 assert.ok(run('skyColors(now).concat(skyTones(now)).every(c=>/^#[0-9a-f]{6}$/.test(c))'));
 assert.equal(run('skyArt(now,600,440).includes("url(#g)")'),sun);
}
// Text must stay readable at every minute, on the veiled sky behind it, all year round.
const contrast=(a,b)=>run(`readable('${a}','${b}')`);
let worst=[99],most=0;
for(const [rise,set] of [["07:12","16:54"],["04:48","20:24"],["06:00","18:00"],["01:10","23:20"],["11:30","12:40"]]){
 run(`weather.report.daily={time:[key()],sunrise:[key()+"T${rise}"],sunset:[key()+"T${set}"]}`);
 for(let m=0;m<1440;m+=5){
  run("previewHour="+m/60);
  const {bg,red,gold,text,veil}=run("({bg:skyColors(now)[0],red:skyColors(now)[2],gold:skyColors(now)[3],veil:skyVeil(now),text:Math.min(...skyTones(now).slice(0,3).map(t=>readable(inkOn(now),veiled(skyColors(now)[0],t,skyVeil(now)))))})");
  if(text<worst[0])worst=[text,rise,m/60];
  most=Math.max(most,veil);
  assert.ok(contrast(red,bg)>4.5&&contrast(gold,bg)>4.5,"accents of "+run("stages[solar(now).phase][0]"));
 }
}
console.log("lowest text contrast",worst.join(" "),"thickest veil",most.toFixed(2));
assert.ok(worst[0]>=4.5&&most<.7,"text is hard to read");
run('weather.report.daily={time:[key()],sunrise:[key()+"T07:12"],sunset:[key()+"T16:54"]}');
assert.equal(run("solar(now).dawn"),7.2);
assert.equal(run("solar(now).dusk"),16.9);
run('weather.report.timezone="Other/City"');
assert.equal(run("solar(now).dusk"),18);
run('weather={};previewHour=null');
assert.equal(run("solar(now).h"),12);
assert.equal(run("solar(now).dawn"),6);
// The minimal sun rises on the left, is highest in the middle at noon and sinks on the right.
run("var journal={sky:'minimal'}");
const place=h=>{run("previewHour="+h);return run("skyLines(now,240,68,'#000','#fff',1)").match(/translate\(([\d.]+) ([\d.]+)\)/).slice(1).map(Number)};
const [rise,noon,late]=[6.1,12,17.8].map(place);
assert.ok(rise[0]<30&&Math.abs(noon[0]-120)<1&&late[0]>210&&noon[1]<rise[1]-25&&noon[1]<late[1]-25);
assert.ok(run("panorama(now)").includes("lines"));
console.log("PASS · Living sky");
