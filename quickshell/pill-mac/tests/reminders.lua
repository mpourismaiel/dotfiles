-- Meeting and task timing, with a pretend clock. Plain Lua, no Hammerspoon.
local dir=arg[0]:match("(.*/)") or "./"
local saved,said={},{}
local function fresh()
    return dofile(dir.."../hammerspoon/reminders.lua")({get=function() return saved end,set=function(v) saved=v end},
        function(m,stage,wait) said[#said+1]=stage.." "..m.title.." "..wait..(m.link and " link" or "") end)
end
local function expect(label,...)
    local want={...}
    assert(table.concat(said,"|")==table.concat(want,"|"),label..": got "..table.concat(said,"|"))
    said={}
end
local base=os.time({year=2026,month=12,day=27,hour=10,min=0})
local function meeting(title,minutes,length,extra)
    local m={title=title,start=(base+minutes*60)*1000,["end"]=(base+(minutes+(length or 30))*60)*1000}
    for k,v in pairs(extra or {}) do m[k]=v end
    return m
end
local r=fresh()
r.meetings({meeting("Sync",0,30),meeting("Sync",0,30,{account="Work",link="https://x"}),meeting("Canceled: Old",0)})
r.tick(base-301);expect("too early")
r.tick(base-300);expect("early","soon Sync 300 link")
r.tick(base-200);expect("once")
r.tick(base);expect("start","now Sync 0 link")
r.tick(base+60);expect("start once")
do
    local room
    local r=dofile(dir.."../hammerspoon/reminders.lua")({get=function() end,set=function() end},function(m) room=m.room end)
    r.meetings({meeting("Plan",0),meeting("Plan",0,30,{room="F9.Maple"}),meeting("Solo",0,30,{room=""})})
    r.tick(base);assert(room==nil,"an empty room is no room")
    r=dofile(dir.."../hammerspoon/reminders.lua")({get=function() end,set=function() end},function(m) room=m.room end)
    r.meetings({meeting("Plan",0),meeting("Plan",0,30,{room="F9.Maple"})})
    r.tick(base);assert(room=="F9.Maple","the room comes from either copy")
end
r=fresh();r.meetings({meeting("Sync",0)});r.tick(base+90);expect("a reload does not repeat")
-- The Mac slept over the start of one and all of another.
r.meetings({meeting("Slept",60,45),meeting("Missed",60,15),meeting("Long ago",20,120)})
r.tick(base+80*60);expect("after sleep","now Slept -1200")
-- An entry typed into the Pill, with and without an end.
r.tick(base+7200-60,{{kind="meeting",title="Typed",date="2026-12-27",time="12:00",endTime=""},{kind="task",title="Task",date="2026-12-27",time=""}})
expect("typed entry","soon Typed 60")
r.tick(base+7200,{{kind="meeting",title="Typed",date="2026-12-27",time="12:00"}});expect("typed start","now Typed 0")
-- Moving a meeting announces it again.
r.meetings({meeting("Moves",200)});r.tick(base+197*60);expect("first time","soon Moves 180")
r.meetings({meeting("Moves",230)});r.tick(base+227*60);expect("new time","soon Moves 180")
r.tick(base+5*86400);assert(next(saved)==nil,"old marks are cleared")
said={}
r.meetings({meeting("Now",-20,60,{link="a"}),meeting("Next",10,30,{link="b"}),meeting("No link",1,30),meeting("Later",300,30,{link="c"})})
assert(r.next(base).title=="Next","the one about to start wins")
assert(r.next(base-600).title=="Now")
local none,coming=r.next(base+3600);assert(none==nil and coming.title=="Later")
assert(r.next(base+86400)==nil)
assert(r.on(base) and not r.on(base-1201) and not r.on(base+2400),"only while a meeting you can join is on")
r.meetings({meeting("Day",-60,1440,{link="d"}),meeting("No link",-5,30)});assert(not r.on(base),"a whole day is not a call")
local times={"10:00","9:00","16:00"}
assert(r.slot(base-3601,times)==nil)
assert(r.slot(base-60,times)=="2026-12-27 09:00")
assert(r.slot(base,times,"2026-12-27 09:00")=="2026-12-27 10:00")
assert(r.slot(base+3600,times,"2026-12-27 10:00")==nil)
assert(r.slot(base+86400,times,"2026-12-27 16:00")=="2026-12-28 10:00")
print("PASS · Meeting and task reminders")
