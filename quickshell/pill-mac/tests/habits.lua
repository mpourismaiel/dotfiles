-- Habit hints with a pretend clock, keys, lock, microphone and screen. Plain Lua.
local clock=os.time({year=2026,month=12,day=28,hour=11})
local date,time=os.date,os.time
os.date=function(f,t) return date(f,t or clock) end
os.time=function(t) return t and time(t) or clock end
local store,sent,out,code,runs={},{},"",0,0
local idle,locked,mic,drawn=0,false,false,true
local private,waiting,onScreen=false,false,false
local hs={settings={get=function(k) return store[k] end,set=function(k,v) store[k]=v end,clear=function(k) store[k]=nil end},
  host={idleTime=function() return idle end},
  caffeinate={sessionProperties=function() return {CGSSessionScreenIsLocked=locked or nil} end},
  audiodevice={defaultInputDevice=function() return {inUse=function() return mic end} end},
  task={new=function(_,cb) return {start=function() runs=runs+1;cb(code,out);return true end,isRunning=function() return false end} end},
  timer={doAfter=function() end}}
local names={"read every day"}
-- The real Focus, so its rules are the ones tested.
local focus=dofile("hammerspoon/focus.lua")(hs)
local habits
local function start()
  onScreen=false
  habits=dofile("hammerspoon/habits.lua")(hs,"x/",function(title,text,_,id,_,_,more)
    sent[#sent+1]={title=title,text=text,id=id,more=more}
    if drawn then onScreen=true;habits.shown() end
  end,function() return names end,{blocked=function() return private or waiting end,
    allowed=function(item) return focus.allowed(item,nil,nil) end,visible=function() return onScreen end})
end
local function close() onScreen=false;habits.answered() end
local function day(n) clock=clock+n*86400 end
local function quiet(why) local n=#sent;habits.tick();habits.tick();assert(#sent==n,why) end
local function card(title,why) local n=#sent;habits.tick();assert(#sent==n+1 and sent[#sent].title==title,why..": "..tostring(sent[#sent] and sent[#sent].title)) end
local function said(id) for _,v in ipairs(store["pill.hintsSaid"] or {}) do if v==id then return true end end return false end

-- The version before marked these as told without showing them.
store["pill.hintsTold"]={"start","plan"};store["pill.hintsAt"]="2026-12-28"
store["pill.hints"]={{id="app:Browser",name="Browser every day",why="old"}}
out="late\tStop by midnight\twhy late\n"
start()
assert(#habits.list()==0,"the old list is not read")

-- Nobody sees the card in any of these, so it waits and nothing is marked.
idle=60;quiet("nobody at the Mac")
assert(#habits.list()==1 and runs==1,"the search does not wait")
idle=0;locked=true;quiet("locked")
locked=false;mic=true;quiet("in a call")
mic=false;private=true;quiet("private mode")
private=false;waiting=true;quiet("asleep, recording or in a meeting")
waiting=false;focus.set({kind="quiet",minutes=0});quiet("Focus: quiet")
focus.set({kind="meetings",minutes=0});quiet("Focus: meetings only")
focus.set({kind="workspace",minutes=0});quiet("Focus: another workspace")
focus.set({kind="off"})
assert(not store["pill.hintsCard"] and not store["pill.hintsSaid"],"nothing shown, nothing marked")

-- A card whose page never drew it was not shown.
drawn=false;habits.tick();habits.tick()
assert(#sent==2 and not store["pill.hintsCard"],"asked again until it is drawn")
drawn=true;idle=59;card("Stop by midnight","shown once someone is there");idle=0
local more=sent[#sent].more
assert(sent[#sent].text=="why late" and sent[#sent].id=="habits","one habit comes with its reason")
assert(more.keep and not more.stay and more.page=="tools" and more.tool=="Habits" and more.kind=="habits","it stays and opens Tools > Habits")
assert(not said("late"),"shown is not answered")
quiet("one card at a time")

-- Reloaded before an answer: again the next usage day, once.
start();quiet("not twice on one day")
clock=clock+14*3600;start();quiet("01:00 is still the same day")
clock=clock+9*3600;card("Stop by midnight","the next day")
quiet("once that day")
day(1);quiet("still on the screen, so not sent again")
close();assert(said("late"))
start();day(1);quiet("answered, so never again")
assert(#habits.list()==1,"the page keeps it until you track or dismiss it")

-- Three at a time, the rest another day.
out=out.."breaks\tTake a break\tw\nchat\tCheck chat\tw\nbusy\tNo meetings\tw\nstart\tStart by 09:30\tw\napp:Read\tRead every day\tw\n"
day(1);card("3 habits to look at","new ones")
assert(sent[#sent].text=="Take a break · Check chat · No meetings")
close();quiet("the fourth waits for another day")
day(1);card("Start by 09:30","marked as told by the old version, but never seen")
assert(#habits.list()==5,"names already tracked are left out")

-- Private mode and Focus take the card down. It comes back after them, the same day.
private=true;onScreen=false;quiet("hidden");private=false
card("Start by 09:30","back after private mode")
focus.set({kind="quiet",minutes=0});onScreen=false;quiet("hidden by Focus");focus.set({kind="off"})
card("Start by 09:30","back after Focus")
quiet("once")
-- Dismissing on the page answers the card, and the id never returns.
habits.dismiss("start")
assert(said("start") and #habits.list()==4)
start();day(1);quiet("dismissed")
for _,h in ipairs(habits.list()) do assert(h.id~="start") end

-- One search a day, after 09:00. A failed one keeps the last list.
local before=runs
habits.find();assert(runs==before,"once a day")
clock=os.time({year=2027,month=1,day=20,hour=8,min=59});habits.find();assert(runs==before,"not before 09:00")
clock=clock+60;code=1;habits.find();assert(runs==before+1 and #habits.list()==4,"a failed search changes nothing")
assert(store["pill.hintsTold"][1]=="start" and #store["pill.hintsTold"]==2 and store["pill.hints"][1].id=="app:Browser","the old settings are left alone")
print("PASS habits: the card waits for you, stays, comes back once a day until answered")
