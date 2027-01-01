-- Changes that fit how you work. Once a day, after 09:00, pill-ui/suggestions.py looks in
-- the usage record. One suggestion a day waits until you are at the Mac, then comes as a
-- card with a picture of now and after. It stays until you answer. Nothing changes before
-- Try it. What was accepted is listed in Appearance > For you, each with Undo.
--   o.script, o.record        the finder, and whether the usage record is on
--   o.state()                 what the Pill has now, for the finder
--   o.now(), o.put(t)         read and set the theme and bars: look, theme, open, closed, before
--   o.act(a,v)                pick a theme or bar, as a click does
--   o.draw(s)                 ask the page for the picture; drawn() brings it
--   o.show(card), o.drop()    put the card on the screen and take it down
--   o.blocked, o.allowed, o.here, o.visible   the same as for the habit card
-- pill.suggestOff      true when suggestions are off. What was accepted stays
-- pill.suggestFound    {day=,list=} the last search
-- pill.suggestMade     what you accepted, oldest first. Each is one small step
-- pill.suggestGone     ids you refused or undid. They never come back
-- pill.suggestCard     {day=,id=,answered=} the last card on the screen, or answer
-- pill.suggestTime     {key=,back=,set=} the theme and bars before a part of the day began
return function(hs,o)
    local api={}
    local DAY_STARTS=6 -- as in usage_report.py
    local up,taken,waiting=false,false,nil
    local function get(k) local v=hs.settings.get("pill.suggest"..k) return type(v)=="table" and v or {} end
    local function set(k,v) hs.settings.set("pill.suggest"..k,v) end
    local function day()
        local t=os.date("*t")
        return os.date("%Y-%m-%d",os.time({year=t.year,month=t.month,day=t.day-(t.hour<DAY_STARTS and 1 or 0),hour=12}))
    end
    local function on() return o.record and hs.settings.get("pill.suggestOff")~=true end
    local function next()
        local found=get("Found")
        if not on() or found.day~=day() or get("Card").answered==day() then return end
        local over={}
        for _,id in ipairs(get("Gone")) do over[id]=true end
        for _,c in ipairs(get("Made")) do over[c.id]=true end
        for _,s in ipairs(found.list or {}) do if not over[s.id] then return s end end
    end
    -- For the page. In private mode it still needs the order of the keys.
    function api.page(private)
        return {on=on() and true or false,record=o.record and true or false,changes=get("Made"),next=not private and next() or nil}
    end
    function api.up() return up end

    -- A theme or bar for a part of the day. It changes once, when the part begins, and goes
    -- back when it ends. What you pick by hand in between stays.
    local function part()
        local h=tonumber(os.date("%H"))
        return h<DAY_STARTS and "evening" or h<12 and "morning" or h<18 and "afternoon" or "evening"
    end
    function api.time()
        local when,want=part(),{}
        for _,c in ipairs(get("Made")) do if c.part==when then want[c.kind]=c.value end end
        local key,was=table.concat({day(),when,want.look or "",want.bar or ""},"|"),get("Time")
        if was.key==key or not was.key and not want.look and not want.bar then return end
        local now,back,put=o.now(),was.back,{}
        if back then
            if now.look==was.set.look then put.look,put.theme,put.before=back.look,back.theme,back.before or false end
            for _,k in ipairs({"open","closed"}) do if now[k]==was.set[k] then put[k]=back[k] end end
            o.put(put)
        end
        local base=o.now()
        if want.look and want.look~=base.look then o.act("look",want.look) end
        if want.bar then o.act("layout",want.bar) end
        local after,same=o.now(),true
        for _,k in ipairs({"look","open","closed"}) do same=same and after[k]==base[k] end
        set("Time",{key=key,back=not same and base or nil,set=not same and after or nil})
        if back or not same then o.changed() end
    end

    function api.find(force)
        if not on() then return end
        local today=day()
        if not force and (tonumber(os.date("%H"))<9 or get("Found").day==today) then return end
        set("Found",{day=today,list={}})
        local task,state=nil,o.state()
        state.changes,state.gone=get("Made"),get("Gone")
        task=hs.task.new("/usr/bin/python3",function(code,out)
            local ok,list=pcall(hs.json.decode,out or "")
            if code==0 and ok and type(list)=="table" then set("Found",{day=today,list=list}) end
        end,{"-I","-B",o.script})
        task:setInput(hs.json.encode(state))
        if task:start() then hs.timer.doAfter(60,function() if task:isRunning() then task:terminate() end end) end
    end
    function api.offer()
        -- Private mode, Focus and the Inbox take every card down. This one comes back.
        if up and not o.visible() then up,taken=false,true end
        if o.blocked() or not o.allowed({app="Pill",kind="suggest"}) then
            if up then up,taken=false,true end
            waiting=nil
            return
        end
        local s=next()
        if not s or up or o.visible() or not o.here() then return end
        if not taken and get("Card").day==day() then return end
        waiting=s
        o.draw(s)
    end
    -- The page drew the picture. Things may have changed since it was asked.
    function api.drawn(v)
        local s=waiting
        waiting=nil
        if not s or type(v)~="table" or v.id~=s.id or type(v.html)~="string" or v.html=="" or o.blocked() then return end
        o.show({id="suggest",key="suggest",kind="suggest",app="Pill",keep=true,title=s.title,text=s.why,mock=v.html,button="Try it",no="No"})
    end
    function api.shown()
        up,taken=true,false
        set("Card",{day=day(),id=(next() or {}).id})
    end
    -- A click on the card itself leads to the list. That is no answer, so it asks again tomorrow.
    function api.opened() up,taken=false,false end
    function api.act(what,id)
        if what=="on" or what=="off" then
            hs.settings.set("pill.suggestOff",what=="off")
            if what=="off" and up then up,taken=false,false;o.drop() end
        elseif what=="try" or what=="no" then
            local s=next()
            if not s or id and id~=s.id then return end
            local made,gone=get("Made"),get("Gone")
            if what=="try" then made[#made+1]=s;set("Made",made) else gone[#gone+1]=s.id;set("Gone",gone) end
            set("Card",{day=day(),id=s.id,answered=day()})
            if up then o.drop() end
            up,taken=false,false
            api.time()
            o.changed()
            return s
        elseif what=="undo" then
            local made,gone=get("Made"),get("Gone")
            for i=#made,1,-1 do
                if made[i].id==id then table.remove(made,i);gone[#gone+1]=id end
            end
            set("Made",made);set("Gone",gone)
            api.time()
        else return end
        o.changed()
    end
    function api.tick() api.time();api.find();api.offer() end
    return api
end
