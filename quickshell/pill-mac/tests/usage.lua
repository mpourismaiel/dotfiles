-- The usage record with a pretend clock, keys, lock and microphone. Plain Lua.
local dir=arg[0]:match("(.*/)") or "./"
local clock=os.time({year=2026,month=12,day=28,hour=10,min=0})
local lastInput,locked,mic,size=clock,false,false,nil
local front={name="Browser",id="app.browser"}
local desk="Work"
local renamed,tickFunction,testing
local function encode(row)
    local keys={}
    for k in pairs(row) do keys[#keys+1]=k end
    table.sort(keys)
    local parts={}
    for _,k in ipairs(keys) do
        local v=row[k]
        parts[#parts+1]='"'..k..'":'..(type(v)=="string" and '"'..v:gsub('["\\]','\\%0')..'"' or tostring(v))
    end
    return "{"..table.concat(parts,",").."}"
end
local function decode(line)
    local t={}
    for k,v in line:gmatch('"([^"]+)":("?[^,}]*"?)') do
        t[k]=v:sub(1,1)=='"' and v:sub(2,-2) or v=="true" or (v~="false" and tonumber(v)) or false
    end
    return t
end
local hs={
    json={encode=encode,decode=decode},
    fs={attributes=function() return size end},
    processInfo={bundleID="org.pill"},
    application={frontmostApplication=function()
        return {name=function() return front.name end,bundleID=function() return front.id end}
    end},
    host={idleTime=function() return clock-lastInput end},
    caffeinate={sessionProperties=function() return {CGSSessionScreenIsLocked=locked or nil} end},
    audiodevice={defaultInputDevice=function() return {inUse=function() return mic end} end},
    timer={doEvery=function(_,f) tickFunction=f;return {} end,doAfter=function() return {} end},
}
local env=setmetatable({hs=hs,os=setmetatable({time=function(t) if t then return os.time(t) end return clock end,
    rename=function(a,b) renamed={a,b} end},{__index=os})},{__index=_G})
local path=os.tmpname()
os.remove(path)
local usage=assert(loadfile(dir.."../hammerspoon/usage.lua","t",env))()(hs,path,function() return desk end,function() return testing end)
usage.tick() -- the first look, a moment after the start
local function rows()
    local out,f={},io.open(path,"r")
    if not f then return out end
    for line in f:lines() do out[#out+1]=decode(line) end
    f:close()
    return out
end
local function last() local r=rows();return r[#r] end
local function count() return #rows() end
local function touch() lastInput=clock end
-- The timer ticks every 15 seconds. Typing touches the keys before each tick.
local function after(seconds,typing)
    while seconds>0 do
        local step=math.min(15,seconds)
        clock=clock+step
        if typing then touch() end
        usage.tick()
        seconds=seconds-step
    end
end
local function show(r) return r and encode(r) or "nothing" end

-- An app counts while it is in front, with the workspace of its desktop.
after(100)
assert(count()==0,"a stay is written when it ends")
usage.frontmost("Editor")
local r=last()
assert(r.app=="Browser" and r.seconds==100 and r.space=="Work",show(r))
-- The Pill in front is no app. The editor keeps counting.
front={name="Pill",id="org.pill"}
after(60);assert(count()==1,"the Pill itself never splits a stay")
-- Moving to a desktop of another workspace ends the stay and starts the next.
desk="Home";after(30)
r=last();assert(r.app=="Editor" and r.seconds==75 and r.space=="Work",show(r))
-- Typing for a minute, then six minutes without keys or clicks: the stay ends where
-- the last input was, and the minutes of idling are not counted.
front={name="Chat",id="app.chat"};touch();usage.frontmost("Chat")
local n=count()
after(60);touch();after(420)
r=last();assert(count()==n+1 and r.app=="Chat" and r.seconds==60 and r.space=="Home",show(r))
-- Back at the keys, the same app counts again. A lock ends it at once.
front={name="Pill",id="org.pill"};touch();after(5)
locked=true;after(60)
r=last();assert(r.app=="Chat" and r.seconds==15,show(r))
locked=false;touch();after(5)
-- Typing on: it is written in pieces of five minutes.
local before=count()
after(310,true)
r=last();assert(count()==before+1 and r.app=="Chat" and r.seconds==300,show(r))
-- A call has no input, but the microphone is on: it counts.
before=count()
lastInput=clock-2000;mic=true
after(310)
r=last();assert(count()==before+1 and r.app=="Chat" and r.seconds>=300 and r.seconds<=315,show(r))
mic=false;touch()
-- Hammerspoon paused or the Mac slept: the stay ends where it was last seen.
before=count()
clock=clock+7200;touch();usage.tick()
r=last();assert(count()==before+1 and r.seconds==10,show(r))
-- A stay that is open ends when the Pill is reloaded.
after(20,true);usage.stop()
r=last();assert(r.app=="Chat" and r.seconds==20,show(r))

-- Habits: every change of a day, and habits added or dropped.
before=count()
usage.habits({habits={{name="Read",days={["2026-12-27"]=1}}}},
    {habits={{name="Read",days={["2026-12-27"]=1,["2026-12-28"]=1}},{name="Run",days={}}}})
local seen={}
for i=before+1,count() do local x=rows()[i];seen[#seen+1]=x.habit..(x.added and " added" or " "..x.day.." "..x.state) end
table.sort(seen)
assert(table.concat(seen,"|")=="Read 2026-12-28 1|Run added",table.concat(seen,"|"))
before=count()
usage.habits({habits={{name="Read",days={["2026-12-28"]=2}}}},{habits={{name="Read",days={["2026-12-28"]=0}}}})
r=last();assert(count()==before+1 and r.day=="2026-12-28" and r.state==0,show(r))
usage.habits({habits={{name="Read",days={}}}},{habits={}})
r=last();assert(r.habit=="Read" and r.removed==true,show(r))
before=count()
usage.habits({habits={{name="Read",days={["2026-12-28"]=1}}}},{habits={{name="Read",days={["2026-12-28"]=1}}},zones={"x"}})
assert(count()==before,"nothing changed, nothing written")

-- Tasks: added, done, undone, removed, and how far from their day. Never a title.
before=count()
usage.entries({{kind="task",date="2026-12-26",title="SECRET-ONE",done=false}},
    {{kind="task",date="2026-12-26",title="SECRET-ONE",done=true},{kind="task",date="2026-12-30",title="SECRET-TWO"}})
seen={}
for i=before+1,count() do local x=rows()[i];seen[#seen+1]=x.task.." "..x.kind.." "..x.due end
table.sort(seen)
assert(table.concat(seen,"|")=="add task 2|done task -2",table.concat(seen,"|"))
usage.entries({{kind="task",date="2026-12-26",title="SECRET-ONE",done=true}},{{kind="task",date="2026-12-26",title="SECRET-ONE",done=false}})
r=last();assert(r.task=="undone",show(r))
usage.entries({{kind="finance",date="2026-12-28",title="SECRET-THREE",amount=-5}},{})
r=last();assert(r.task=="remove" and r.kind=="finance" and r.amount==nil,show(r))
local f=io.open(path);local text=f:read("a");f:close()
assert(not text:find("SECRET",1,true),"a title reached the file")

-- Controls: an Org tick says done or undone, with no title.
usage.action("org",{action="toggle",done=false,name="SECRET-FOUR"})
r=last();assert(r.action=="org" and r.detail=="done",show(r))
usage.action("org",{action="toggle",done=true,name="SECRET-FOUR"})
assert(last().detail=="undone")
usage.action("quick","volume",40);assert(last().detail=="volume")
-- The page asks for these by itself when it opens. That is not someone using a control.
before=count()
for _,name in ipairs({"sound","wifi","bluetooth"}) do usage.action("quick",name) end
usage.action("utility","Devices");usage.action("utility","Activity");usage.action("summary");usage.action("fit",{w=600,h=300});usage.action("suggestDrawn",{id="x",html="x"});usage.action("shelf",{action="refresh"})
assert(count()==before,"the page talking to itself was written")
usage.action("quick","wifi",false);r=last();assert(count()==before+1 and r.detail=="wifi",show(r))
usage.action("viewed","calendar:persian");r=last();assert(r.action=="viewed" and r.detail=="calendar:persian",show(r))
usage.action("viewed",("x"):rep(41));assert(last().detail==nil,"a long name")
usage.action("suggest",{["do"]="try",id="tools:SECRET-FIVE"});assert(last().detail=="try")
f=io.open(path);text=f:read("a");f:close()
assert(not text:find("SECRET",1,true),"a title reached the file")

-- While a live test drives the Pill, nothing is written.
before=count();testing=true;usage.action("look","orbit");usage.page("menu");clock=clock+5;usage.page("idle");testing=false
assert(count()==before,"a test was taken for use")

-- The summary counts every kind of row, and a full file is set aside, not overwritten.
local counts=usage.summary()
assert(counts["app seconds Editor"]==90 and counts["app seconds Browser"]==100 and counts["habit added"]==1 and counts["task add"]==1,"summary")
size=6000000;usage.action("quick","volume",1)
assert(renamed and renamed[1]==path and renamed[2]:find(path..".",1,true)==1 and not renamed[2]:find("%.old$"),"rotation")
os.remove(path)
print("PASS usage: apps while in use, idle, lock, call, sleep, habits, tasks without titles, rotation")
