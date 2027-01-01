-- When to say what about meetings and tasks. It holds no timer and reads no clock
-- of its own: tick(now) decides, so a missed moment is caught up after sleep.
return function(store,notify,lead)
    lead=lead or 300
    -- A meeting that began longer ago than this is no longer news.
    local late=1800
    local api={}
    local synced={}
    local told=store.get() or {}
    function api.meetings(list) synced=type(list)=="table" and list or {} end
    local function moment(date,time)
        local y,m,d=(date or ""):match("^(%d+)-(%d+)-(%d+)$")
        local h,min=(time or ""):match("^(%d+):(%d+)")
        return y and h and os.time({year=y,month=m,day=d,hour=h,min=min})
    end
    -- The same meeting often sits in two calendars. Keep the copy with a link.
    local function all(entries)
        local rows,byKey={},{}
        local function add(row)
            local key=row.start.." "..row.title
            row.key=key
            local old=byKey[key]
            if not old then byKey[key]=row;rows[#rows+1]=row
            else
                old.room=old.room or row.room
                if not old.link and row.link then old.link,old.account=row.link,row.account end
            end
        end
        for _,e in ipairs(synced) do
            -- Exchange keeps a cancelled meeting in the calendar with this prefix.
            local title=e.title or "Untitled event"
            if not title:match("^Cancell?ed:") then
                add({title=title,start=math.floor(e.start/1000),finish=e["end"] and math.floor(e["end"]/1000),account=e.account,link=e.link,room=e.room~="" and e.room or nil})
            end
        end
        for _,e in ipairs(entries or {}) do
            local start=e.kind=="meeting" and moment(e.date,e.time)
            if start then add({title=e.title or "Untitled event",start=start,finish=moment(e.date,e.endTime),account=e.account}) end
        end
        table.sort(rows,function(a,b) return a.start<b.start end)
        return rows
    end
    function api.tick(now,entries)
        local changed=false
        for key,seen in pairs(told) do
            if now-(tonumber(key:match("^%d+")) or 0)>172800 then told[key]=nil;changed=true end
        end
        for _,m in ipairs(all(entries)) do
            local wait,seen=m.start-now,told[m.key]
            local finish=m.finish and m.finish>m.start and m.finish or m.start+late
            local stage
            if wait>0 and wait<=lead and not seen then stage="soon"
            elseif wait<=0 and -wait<late and now<finish and seen~="now" then stage="now" end
            if stage then
                told[m.key]=stage;changed=true
                notify(m,stage,wait)
            end
        end
        if changed then store.set(told) end
    end
    -- What the join key opens: a meeting that starts within 15 minutes or is still
    -- on, the latest one first. Otherwise the second result is the next to come.
    function api.next(now,entries)
        local current,coming
        for _,m in ipairs(all(entries)) do
            local finish=m.finish or m.start+3600
            if m.link and finish>now then
                if m.start<=now+900 then current=m elseif not coming then coming=m end
            end
        end
        return current,coming
    end
    -- A meeting you can join is on now. Something that fills the whole day is not a call.
    function api.on(now,entries)
        for _,m in ipairs(all(entries)) do
            local finish=m.finish or m.start+3600
            if m.link and m.start<=now and now<finish and finish-m.start<28800 then return true end
        end
        return false
    end
    -- The latest reminder time that has passed today, or nil once it was used.
    function api.slot(now,times,used)
        local day,clock,latest=os.date("%Y-%m-%d",now),os.date("%H:%M",now),nil
        for _,time in ipairs(times) do
            time=("0"..time):sub(-5)
            if time<=clock and (not latest or time>latest) then latest=time end
        end
        latest=latest and day.." "..latest
        return latest~=used and latest or nil
    end
    return api
end
