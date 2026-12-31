-- Replay connector results against accounts.lua with fake tasks and a fake clock.
local dir=debug.getinfo(1,"S").source:sub(2):match("(.*/)")
local now,runs,reply,sent=100000,0,nil,nil
local mail,mailRuns,ended,late={status="ready",inboxes={}},0,0,nil
local fake={json=hs.json,timer={doAfter=function(_,f) late=f;return {stop=function() late=nil end} end},task={new=function(path,done,collect,args)
    local connector=args[#args]:match("work%.py$")
    return {setInput=function()end,terminate=function() ended=ended+1;done(15,"") end,start=function()
        if connector then
            runs=runs+1
            local r=reply
            if r=="hold" then return true end
            done(r and 0 or 1,r and hs.json.encode(r) or "")
        else
            local key=args[#args]
            if key=="mail" then
                mailRuns=mailRuns+1
                if mail=="hold" then return true end
                done(mail and 0 or 1,mail and hs.json.encode({mail=mail}) or "")
                return true
            end
            done(0,hs.json.encode({[key]={status="ready",connected={},events={},inboxes={}}}))
        end
        return true
    end}
end}}
local env=setmetatable({hs=fake,os=setmetatable({time=function() return now end},{__index=os})},{__index=_G})
local saved
local store={get=function() return saved end,set=function(v) saved=v end}
local function start()
    return assert(loadfile(dir.."../hammerspoon/accounts.lua","t",env))()("/x/","/ui/",
        {{label="Work",email="me@example.com",connector={script="work.py"}}},function(_,v) sent=v end,store)
end
local good={events={{uid="1",account="Work",title="Review",start=1,["end"]=2}},inbox={label="Work",messages={}}}
local function shown() return #(sent.calendar.events or {}) end
local sync=start()
reply="hold";sync()
assert(sent.connector=="loading","first sync must say it is loading, got "..tostring(sent.connector))
sync=start();reply=good;sync()
assert(shown()==1 and not sent.connector,"events arrive")
now=now+1000;reply={status="offline"};sync()
assert(shown()==1,"one failed refresh must not remove the events")
assert(sent.connector=="offline","the failure is still reported")
now=now+1000;reply=good;sync()
assert(not sent.connector,"it must recover without a manual refresh")
-- Healthy, it asks every 15 minutes, not every 3.
local healthy=runs;reply=good
for _=1,30 do now=now+60;sync() end
assert(runs-healthy>=1 and runs-healthy<=3,"a healthy connector asks every 15 minutes, got "..(runs-healthy).." in 30")
now=now+1000;reply=nil;sync()
local before=runs
for _=1,20 do now=now+30;sync() end
assert(runs-before==0,"an unreachable server is left alone for 15 minutes, got "..(runs-before))
for _=1,20 do now=now+60;sync() end
assert(runs-before>=1 and runs-before<=2,"then asked again, slowing down, got "..(runs-before))
now=now+4000;reply={status="signin"};sync()
assert(shown()==1 and sent.connector=="signin")
before=runs
for _=1,50 do now=now+4000;sync() end
assert(runs==before,"never repeat a refused sign-in by itself")
reply=good;sync("refresh")
assert(runs==before+1 and not sent.connector,"Refresh tries again")
-- The Pill reloads while the server is down. The events must still be there.
good.events[1].notes="Private words https://meet.example.com/abc more words"
now=now+200;reply=good;sync("refresh")
local at=now
assert(not hs.json.encode({saved}):find("Private words"),"invitation text must not be saved")
assert(not hs.json.encode({saved}):find("inbox"),"mail must not be saved")
now=now+500;reply="hold";sync=start();sync()
assert(shown()==1,"a reload must show the saved events at once")
assert(sent.calendar.events[1].notes:find("https://meet.example.com/abc",1,true),"the Join link survives")
local function hasMail() for _,b in ipairs(sent.mail.inboxes or {}) do if b.label=="Work" then return true end end end
before=runs;sync=start();sync()
assert(runs==before+1 and sent.connectorReading,"a reload asks for the mail it does not save, and says so")
reply=good;at=now;sync=start();sync()
assert(shown()==1 and hasMail() and not sent.connector and not sent.connectorReading,"and shows it")
before=runs;sync()
assert(runs==before,"but only once")
now=now+1000;sync=start();reply={status="offline"};sync()
assert(shown()==1 and sent.connector=="offline","a reload while offline must keep the events")
assert(sent.connectorAt==at,"it says when the events were read")
now=now+20000;before=runs
for _=1,40 do now=now+60;sync() end
assert(runs-before>=1 and runs-before<=3,"an unreachable server is asked rarely, got "..(runs-before))
-- Reloads must not reset the slowing down, and it slows to once an hour.
before=runs
for _=1,40 do now=now+60;sync=start();sync() end
assert(runs-before<=1,"reloads must not ask a silent server more often, got "..(runs-before))
before=runs
for _=1,360 do now=now+60;sync() end
assert(runs-before>=5 and runs-before<=6,"a silent server is asked once an hour, got "..(runs-before).." in six")
reply={status="signin"};sync("refresh")
before=runs
for _=1,20 do now=now+4000;sync=start();sync() end
assert(runs==before and sent.connector=="signin" and shown()==1,"a reload must not repeat a refused sign-in")
reply=good;sync("refresh")
assert(runs==before+1 and not sent.connector,"Refresh tries again after a reload")
reply=nil;saved.email="other@example.com";sync=start();sync()
assert(shown()==0,"never show another account's events")
-- Mail is slow or silent while the Mac is busy. The last list must stay.
reply=good;mail="hold";sync=start();sync()
assert(sent and sent.mail.status=="loading","the first read says it is reading, got "..tostring(sent.mail.status))
assert(late,"a read has a time limit")
late();assert(ended==1 and sent.mail.status=="error","a stuck read is ended")
mail={status="ready",inboxes={{label="Home",unread=1,messages={{subject="Hi",sender="Sam"}}}}}
local asked=mailRuns;now=now+31;sync()
assert(mailRuns==asked+1 and #sent.mail.inboxes>=1,"a failed read is tried again soon")
local function kept() for _,b in ipairs(sent.mail.inboxes) do if b.label=="Home" and b.messages[1].subject=="Hi" then return true end end end
mail=nil;now=now+200;sync()
assert(kept() and sent.mail.status=="ready" and sent.mail.late,"a failed read keeps the last messages")
mail={status="error"};now=now+200;sync()
assert(kept(),"an error from Mail keeps them too")
mail={status="ready",inboxes={{label="Home",unread=0,messages={{subject="Hi",sender="Sam"}}}}};now=now+200;sync()
assert(kept() and not sent.mail.late,"and it recovers")
print("PASS connector keeps events, retries, survives a reload and stops after a refused sign-in")
