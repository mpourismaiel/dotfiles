-- A window that draws nothing restarts the Pill, once. Plain Lua with a pretend picture.
local dir=arg[0]:match("(.*/)") or "./"
local alpha,shots,timers,store,restarts,busy=0,0,{},{},0,false
local hs={
    window={snapshotForID=function() shots=shots+1;return alpha and {size=function() return {w=400,h=32} end,
        colorAt=function(_,p) return {alpha=p.x>300 and alpha or 0} end} end},
    settings={get=function(k) return store[k] end,set=function(k,v) store[k]=v end},
    timer={doAfter=function(_,fn) timers[#timers+1]=fn;return {} end}}
local visible=dofile(dir.."../hammerspoon/visible.lua")(hs)
local check=visible.watch(function() return 1 end,function() return busy end,function() restarts=restarts+1 end)
local function later() local list=timers;timers={};for _,fn in ipairs(list) do fn() end end
alpha=1;check();assert(#timers==0,"a drawn window is left alone")
alpha=nil;check();assert(#timers==0,"no picture means no verdict")
alpha=0;busy=true;check();assert(#timers==0,"asleep or recording: not judged")
busy=false;check();check();assert(#timers==1,"one second look at a time")
alpha=1;later();assert(restarts==0,"drawn at the second look")
alpha=0;check();later();assert(restarts==1,"blank twice restarts")
check();later();assert(restarts==1,"not again within ten minutes")
store["pill.blankRestart"]=os.time()-601;check();later();assert(restarts==2,"later it may")
print("PASS blank window check")
