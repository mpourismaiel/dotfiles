-- Habit hints: found once a day, told once, dismissed ones and existing names left out.
local store,sent,out,runs={},{},"",0
local hs={settings={get=function(k) return store[k] end,set=function(k,v) store[k]=v end},
  task={new=function(_,cb) return {start=function() runs=runs+1;cb(0,out);return true end,isRunning=function() return false end} end},
  timer={doAfter=function() end}}
local names={"read every day"}
local habits=dofile("hammerspoon/habits.lua")(hs,"x/",function(title,text,_,_,_,_,more) sent[#sent+1]={title,text,more} end,function() return names end)
out="start\tStart before 09:30\twhy\nplan\tCheck Agenda\twhy\nfinish\tFinish tasks\twhy\napp:Read\tRead every day\twhy\n"
habits.find(true)
assert(#habits.list()==3,"names already tracked are left out")
assert(#sent==1 and sent[1][1]=="Habits found" and sent[1][3].kind=="habits" and sent[1][3].page=="tools","one pop-up")
assert(sent[1][2]=="Start before 09:30 · Check Agenda · Finish tasks")
habits.find(true)
assert(#sent==1,"the same hints are not told twice")
habits.dismiss("plan")
assert(#habits.list()==2)
out="start\tStart before 09:30\twhy\nsleep\tSleep by 23:00\twhy\n"
habits.find(true)
assert(#sent==2 and sent[2][2]=="Sleep by 23:00","only the new one is told")
local before=runs
habits.find()
assert(runs==before,"asked only once a day")
print("PASS habits: once a day, told once, dismissed and tracked left out")
