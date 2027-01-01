-- Habits the usage record suggests. Once a day, after 09:00, the finder in pill-ui/usage_report.py
-- reads the record. What it found waits until you are at the Mac, then comes as one card
-- that stays until you open or close it. You rename, track or dismiss each one in
-- Tools > Habits. Dismissed hints never come back.
--   notify    shows the card
--   names     the habits you already track
--   blocked   true in private mode, asleep, recording or in a meeting
--   allowed   what Focus says about the card
--   visible   whether a card is on the screen now
-- pill.hintsFound  {day=,list=} the last search
-- pill.hintsSaid   ids on a card you opened or closed
-- pill.hintsCard   {day=,ids=} the last card that was really on the screen
-- pill.hintsGone   ids you tracked or dismissed
-- pill.hints, pill.hintsAt and pill.hintsTold belong to the version before and are not
-- read. Its cards were marked as told without being seen, so those ids get one real card.
return function(hs,root,notify,names,is)
    local api={}
    -- usage_report.py has the same hour: work past midnight belongs to the day before.
    local DAY_STARTS,AWAY,MOST=6,60,3
    local up,taken=false,false
    local function get(k) local v=hs.settings.get(k) return type(v)=="table" and v or {} end
    local function has(set,id) for _,v in ipairs(set or {}) do if v==id then return true end end end
    local function add(key,ids)
        local set=get(key)
        for _,id in ipairs(ids) do if not has(set,id) then set[#set+1]=id end end
        hs.settings.set(key,set)
    end
    local function day()
        local t=os.date("*t")
        return os.date("%Y-%m-%d",os.time({year=t.year,month=t.month,day=t.day-(t.hour<DAY_STARTS and 1 or 0),hour=12}))
    end
    function api.list()
        local gone,tracked,out=get("pill.hintsGone"),{},{}
        for _,n in ipairs(names()) do tracked[tostring(n):lower()]=true end
        for _,h in ipairs(get("pill.hintsFound").list or {}) do
            if not has(gone,h.id) and not tracked[h.name:lower()] then out[#out+1]=h end
        end
        return out
    end
    -- You opened the card, closed it, or used the list it leads to.
    function api.answered()
        up,taken=false,false
        local ids=get("pill.hintsCard").ids
        if not ids or #ids==0 then return end
        add("pill.hintsSaid",ids)
        hs.settings.set("pill.hintsCard",{day=day(),ids={}})
    end
    function api.dismiss(id) add("pill.hintsGone",{id});api.answered() end
    -- Really at the Mac: unlocked, keys or pointer used in the last minute, no call.
    local function here()
        local ok,session=pcall(hs.caffeinate.sessionProperties)
        if not ok or type(session)~="table" or session.CGSSessionScreenIsLocked then return false end
        if hs.host.idleTime()>=AWAY then return false end
        local found,device=pcall(hs.audiodevice.defaultInputDevice)
        if found and device then
            local asked,on=pcall(device.inUse,device)
            if asked and on then return false end
        end
        return true
    end
    api.here=here
    local offered
    -- The card's page says when it is drawn. Only then does it count as shown.
    function api.shown()
        if not offered then return end
        up,taken=true,false
        hs.settings.set("pill.hintsCard",{day=day(),ids=offered})
        offered=nil
    end
    function api.offer()
        local open=not is.blocked() and is.allowed({app="Pill",kind="habits"})
        -- Private mode and Focus take every card down. This one comes back after them.
        if not open then if up then up,taken=false,true end return end
        if not here() then return end
        if not taken and (get("pill.hintsCard").day==day() or up and is.visible()) then return end
        local said,fresh=get("pill.hintsSaid"),{}
        for _,h in ipairs(api.list()) do if #fresh<MOST and not has(said,h.id) then fresh[#fresh+1]=h end end
        if #fresh==0 then return end
        local ids,lines={},{}
        for i,h in ipairs(fresh) do ids[i],lines[i]=h.id,h.name end
        offered=ids
        local one=#fresh==1
        notify(one and fresh[1].name or #fresh.." habits to look at",one and fresh[1].why or table.concat(lines," · "),
            nil,"habits",nil,nil,{kind="habits",page="tools",tool="Habits",key="habits",keep=true})
    end
    function api.find(force)
        local today=os.date("%Y-%m-%d")
        local last=get("pill.hintsFound")
        if not force and (tonumber(os.date("%H"))<9 or last.day==today) then return end
        hs.settings.set("pill.hintsFound",{day=today,list=last.list or {}})
        local task
        task=hs.task.new("/usr/bin/python3",function(code,out)
            if code~=0 then return end
            local found={}
            for line in (out or ""):gmatch("[^\n]+") do
                local id,name,why=line:match("^(.-)\t(.-)\t(.*)$")
                if id then found[#found+1]={id=id,name=name,why=why} end
            end
            hs.settings.set("pill.hintsFound",{day=today,list=found})
        end,{"-I","-B",root.."../../pill-ui/usage_report.py","--hints"})
        if task:start() then hs.timer.doAfter(60,function() if task:isRunning() then task:terminate() end end) end
    end
    function api.tick() api.find();api.offer() end
    return api
end
