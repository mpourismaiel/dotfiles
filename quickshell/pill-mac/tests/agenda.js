const fs=require('fs'),vm=require('vm'),assert=require('node:assert/strict');
const ctx=vm.createContext({list:x=>x,pad:String,key:d=>d.toISOString().slice(0,10)});
vm.runInContext(fs.readFileSync(__dirname+'/../../pill-ui/panels.js','utf8'),ctx);
const event={start:1000,end:2000,uid:"ABC",account:"A"};
ctx.events=[event,{...event,uid:"abc"},{...event,start:3000},{...event,account:"B"}];
assert.equal(vm.runInContext("remote.calendar.events=events;synced().length",ctx),3);
console.log('PASS recurring events and account-scoped deduplication');
assert.equal(ctx.overlaps(event,[{start:2000,end:2100}]),false);
assert.equal(ctx.overlaps(event,[{start:1900,end:2100}]),true);
assert.equal(ctx.overlaps(event,[{start:900,end:2100,allDay:true}]),false);
ctx.esc=x=>x;ctx.data={meetingZone:"Europe/Paris"};
for(const [month,time] of [[0,"13:00"],[6,"14:00"]]){
  assert.ok(ctx.cityTime({start:Date.UTC(2026,month,10,12)}).includes(time));
}
assert.equal(ctx.cityTime({start:1000,allDay:true}),"");
assert.ok(ctx.cityTime({start:Date.UTC(2026,0,10,22),end:Date.UTC(2026,0,10,23,30)}).includes("11 Jan 00:30"));
ctx.data={meetingZone:"Nowhere"};assert.equal(ctx.cityTime({start:1000}),"");
ctx.data={};assert.equal(ctx.cityTime({start:1000}),"");
console.log("PASS meeting times in a second city");
