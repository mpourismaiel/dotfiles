-- What gets used, on this Mac only: Pill pages and controls, the app in front and for
-- how long, habit ticks, and when tasks are added or finished. It records names, days
-- and times. It never records a window title, message, link, copied text, task or
-- meeting title, or amount. Off unless local.lua turns it on.
-- Every row is one JSON line. "at" is the second it ended. A row is one of:
--   {page=,seconds=,by=}          time on a Pill page
--   {action=,detail=}              a control used. "viewed" is the view a visit to Calendar,
--                                  Done or Inbox ended in, such as calendar:persian
--   {app=,seconds=,space=}         an app in front while the Mac was in use, and the
--                                  workspace of the desktop it was on
--   {habit=,day=,state=}           0 none, 1 done, 2 missed, 3 frozen; or added, removed
--   {task=,kind=,due=}             add, done, undone or remove. due is the days from
--                                  today to the task's day, negative when it is past
-- paused: true while a live test drives the Pill, so a test is never taken for use.
return function(hs,path,space,paused)
    local api={}
    local named={look=true,theme=true,layout=true,closedBar=true,quick=true,tool=true,alert=true,clip=true,join=true,key=true,focusMode=true,org=true,viewed=true,suggest=true}
    -- These are the page talking to itself, not the person using it.
    local quiet={ready=true,surface=true,fit=true,launcherIcons=true,weather=true,sync=true,connect=true,open=true,meetings=true,hang=true,hangMove=true,journal=true,summary=true,suggestDrawn=true}
    local AWAY,PIECE,SHORTEST,STEP=300,300,2,15
    local opened
    local function write(row)
        if paused and paused() then return end
        row.at=row.at or os.time()
        local size=hs.fs.attributes(path,"size")
        -- A full file is set aside under its date. Nothing is ever overwritten.
        if size and size>5000000 then os.rename(path,path.."."..os.date("%Y%m%d-%H%M%S")) end
        local f=io.open(path,"a")
        if not f then return end
        f:write(hs.json.encode(row),"\n");f:close()
    end
    function api.page(name,how)
        if opened and opened.name~=name and opened.name~="idle" then
            write({page=opened.name,seconds=os.time()-opened.at,by=opened.how})
        end
        if not opened or opened.name~=name then opened={name=name,at=os.time(),how=how} end
    end
    -- asked: what a quick control was told to do. Without it the page only reads a value, as
    -- it does for sound, Wi-Fi and Bluetooth each time the Tray opens.
    local function reads(name,detail,asked)
        return quiet[name] or name=="quick" and asked==nil or name=="utility" and (detail=="Devices" or detail=="Activity")
            or name=="shelf" and type(detail)=="table" and detail.action=="refresh"
    end
    function api.action(name,detail,asked)
        if reads(name,detail,asked) then return end
        if name=="org" and type(detail)=="table" then
            -- The page sends the state before the click, so a ticked task is now undone.
            detail=detail.action=="toggle" and (detail.done and "undone" or "done") or detail.action
        elseif type(detail)=="table" then detail=detail.kind or detail["do"] end
        write({action=name,detail=named[name] and type(detail)=="string" and #detail<=(name=="viewed" and 40 or 20) and detail or nil})
    end

    -- Apps. The app in front counts while the Mac is in use. It stops at a lock, after
    -- five minutes without keys or clicks, and when Hammerspoon was paused or asleep.
    -- A call counts as use while the microphone is on. The Pill itself never counts.
    local current,lastApp,lastTick,away
    local function where()
        if not space then return "" end
        local ok,label=pcall(space)
        return ok and type(label)=="string" and label or ""
    end
    local function frontName()
        local ok,app=pcall(hs.application.frontmostApplication)
        if not ok or not app or app:bundleID()==hs.processInfo.bundleID then return nil end
        return app:name()
    end
    local function close(at)
        if current and at-current.at>=SHORTEST then
            write({app=current.name,seconds=at-current.at,space=current.space~="" and current.space or nil,at=at})
        end
        current=nil
    end
    local function begin(name,at)
        if name then current={name=name,at=at,space=where()};lastApp=name end
    end
    local function inUse()
        local ok,session=pcall(hs.caffeinate.sessionProperties)
        if ok and type(session)=="table" and session.CGSSessionScreenIsLocked then return false,0,true end
        local idle=hs.host.idleTime()
        if idle<AWAY then return true,idle,false,false end
        local mic=false
        local found,device=pcall(hs.audiodevice.defaultInputDevice)
        if found and device then
            local asked,on=pcall(device.inUse,device)
            mic=asked and on==true
        end
        return mic,idle,false,mic
    end
    local function tick()
        local now=os.time()
        local gap=lastTick and now-lastTick or 0
        lastTick=now
        -- Slept, or paused for a while: the stay ended where it was last seen.
        if current and gap>STEP*4 then close(now-gap) end
        local active,idle,locked,calling=inUse()
        if not active then
            if current then close(math.max(current.at,locked and now or now-idle)) end
            away=true
            return
        end
        away=false
        local front=frontName() or lastApp
        if not current then begin(front,now)
        elseif front and front~=current.name then close(now);begin(front,now)
        -- A long stay is written in pieces, but only just after input, so the minutes
        -- before the person walked away are never counted.
        elseif (now-current.at>=PIECE and (idle<STEP or calling)) or where()~=current.space then
            local name=current.name
            close(now);begin(name,now)
        end
    end
    -- The watcher tells at once when another app comes to the front. The timer checks
    -- the rest.
    function api.frontmost(name)
        lastApp=name
        if away or (current and current.name==name) then return end
        local now=os.time()
        close(now);begin(name,now)
    end
    function api.stop() close(os.time()) end
    lastApp=frontName()
    -- The first look waits until the workspaces are known, or the first stay of every
    -- start would have no workspace.
    if hs.timer then
        api.timer=hs.timer.doEvery(STEP,tick)
        api.first=hs.timer.doAfter(3,tick)
    else tick() end
    api.tick=tick

    -- Habits: each change of a day, and a habit being added or dropped.
    function api.habits(old,new)
        local before,seen={},{}
        for _,h in ipairs(type(old)=="table" and old.habits or {}) do before[h.name]=type(h.days)=="table" and h.days or {} end
        for _,h in ipairs(type(new)=="table" and new.habits or {}) do
            seen[h.name]=true
            local was,days=before[h.name],type(h.days)=="table" and h.days or {}
            if was==nil then write({habit=h.name,added=true}) end
            was=type(was)=="table" and was or {}
            for day,state in pairs(days) do
                if (was[day] or 0)~=state then write({habit=h.name,day=day,state=state}) end
            end
            for day,state in pairs(was) do
                if days[day]==nil and state~=0 then write({habit=h.name,day=day,state=0}) end
            end
        end
        for name in pairs(before) do if not seen[name] then write({habit=name,removed=true}) end end
    end

    -- Tasks, meetings and finance entries. Only that something was added, finished or
    -- removed, of which kind, and how far from its day. The page sends the whole list.
    local function dayNumber(text)
        local y,m,d=tostring(text or ""):match("^(%d+)-(%d+)-(%d+)$")
        return y and math.floor(os.time({year=y,month=m,day=d,hour=12})/86400+.5)
    end
    local function due(e)
        local a,b=dayNumber(e.date),dayNumber(os.date("%Y-%m-%d",os.time()))
        return a and b and a-b or nil
    end
    local function grouped(items)
        local map={}
        for _,e in ipairs(type(items)=="table" and items or {}) do
            local sig=table.concat({e.kind or "",e.date or "",e.time or "",e.title or ""},"\0")
            map[sig]=map[sig] or {}
            table.insert(map[sig],e)
        end
        return map
    end
    function api.entries(old,new)
        local before,after=grouped(old),grouped(new)
        for sig,items in pairs(after) do
            local was=before[sig] or {}
            for i,e in ipairs(items) do
                local p=was[i]
                if not p then write({task="add",kind=e.kind,due=due(e)})
                elseif (p.done and true or false)~=(e.done and true or false) then
                    write({task=e.done and "done" or "undone",kind=e.kind,due=due(e)})
                end
            end
            for i=#items+1,#was do write({task="remove",kind=was[i].kind,due=due(was[i])}) end
        end
        for sig,was in pairs(before) do
            if not after[sig] then for _,p in ipairs(was) do write({task="remove",kind=p.kind,due=due(p)}) end end
        end
    end

    -- How often each page and control was used since the file began, and the seconds in
    -- each app. Older, full files are named usage.jsonl.<date> and are not counted here.
    function api.summary()
        local counts,f={},io.open(path,"r")
        if not f then return counts end
        for line in f:lines() do
            local ok,row=pcall(hs.json.decode,line)
            if ok and type(row)=="table" then
                local name
                if row.page then name="page "..row.page
                elseif row.app then name="app seconds "..row.app
                elseif row.habit then name="habit "..(row.added and "added" or row.removed and "removed" or "day")
                elseif row.task then name="task "..row.task
                elseif row.action then name=row.action..(row.detail and " "..row.detail or "") end
                if name then counts[name]=(counts[name] or 0)+(row.app and row.seconds or 1) end
            end
        end
        f:close()
        return counts
    end
    return api
end
