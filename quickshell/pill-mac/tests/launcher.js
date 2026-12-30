const fs=require("fs"),vm=require("vm"),assert=require("assert");
const code=fs.readFileSync(__dirname+"/../hammerspoon/launcher.js","utf8").match(/function calculate[\s\S]*?(?=function launcherMatches)/)[0];
const box={};vm.runInNewContext(code,box);
const cases={"12*(3+4)":84,"2^3^2":512,"-2^2":-4,"200+10%":220,"200-10%":180,"50% of 80":40,"sqrt(16)+1":5,"0.1+0.2":.3,"7/2":3.5,"3 x 4":12,"2*-3":-6,"1,200/4":300};
for(const [text,value] of Object.entries(cases))assert.strictEqual(box.calculate(text),value,text);
for(const text of ["","firefox","12","1/0","2+","(3","alert(1)","1;2","x"])assert.strictEqual(box.calculate(text),null,text);
console.log("PASS calculator");
