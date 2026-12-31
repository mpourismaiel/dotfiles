-- Only account labels and matching results reach WebKit. Never persist mail. The
-- connector's last events are kept in store, without invitation text, with when and
-- how it was last asked, so a reload still shows them and does not ask again.
-- assets is the shared pill-ui folder, where accounts.js is.
return function(root, assets, accounts, emit, store)
    if not accounts or #accounts==0 then return function() end end
    local active, last, labels={},{},{}
    for _,a in ipairs(accounts) do table.insert(labels,a.label) end
    local web={}
    for i,a in ipairs(accounts) do if a.web then web[tostring(i)]=true end end
    -- Calendar should be usable even while Mail is busy.
    local snapshot={labels=labels,web=web,calendar={},mail={}}
    -- Mail answers in seconds, or not at all while the Mac is busy.
    local limit=60
    local bridge,external
    local failures=0
    for _,a in ipairs(accounts) do
        if type(a.connector)=="table" and a.connector.script and a.email then bridge=a end
    end
    local saved=bridge and store and store.get()
    if type(saved)=="table" and saved.email==bridge.email then
        external={status=saved.status or not saved.asked and "loading" or nil,events=saved.events,at=saved.at,mail=saved.mail}
        -- A reload is not a reason to ask again, least of all after a refused sign-in.
        last.connector=saved.asked and math.min(saved.asked,os.time())
        failures=saved.failures or 0
        -- Its mail is never saved, so ask once for it if the last answer was good.
        if saved.asked and not saved.status and saved.mail then last.connector=nil;external.reading=true end
    end
    local function save()
        if not store then return end
        local events={}
        for i,event in ipairs(external.events or {}) do
            local copy,links={},{}
            for k,v in pairs(event) do copy[k]=v end
            for link in (event.notes or ""):gmatch("https?://[^%s<>\"]+") do links[#links+1]=link end
            copy.notes=table.concat(links,"\n")
            events[i]=copy
        end
        store.set({email=bridge.email,at=external.at,events=external.events and events,
            mail=external.mail,status=external.status,asked=last.connector,failures=failures})
    end
    local function publish()
        local result={labels=labels,web=web,calendar=snapshot.calendar,mail=snapshot.mail}
        if bridge then
            result.connector=external and external.status or not external and "loading" or nil
            result.connectorLabel=bridge.label
            result.connectorReading=external and external.reading
            result.connectorAt=external and external.at
        end
        if external then
            local cal,mail=snapshot.calendar,snapshot.mail
            local connected,events,inboxes={},{},{}
            local hasCalendar,hasMail=false,false
            for _,label in ipairs(cal.connected or {}) do
                connected[#connected+1]=label
                if label==bridge.label then hasCalendar=true end
            end
            for _,box in ipairs(mail.inboxes or {}) do
                inboxes[#inboxes+1]=box
                if box.label==bridge.label then hasMail=true end
            end
            if external.events and not hasCalendar then
                for _,event in ipairs(cal.events or {}) do events[#events+1]=event end
                for _,event in ipairs(external.events) do events[#events+1]=event end
                table.sort(events,function(a,b)return a.start<b.start end)
                connected[#connected+1]=bridge.label
                result.calendar={status=cal.status,late=cal.late,connected=connected,events=events}
            end
            if external.inbox and not hasMail then
                inboxes[#inboxes+1]=external.inbox
                result.mail={status=mail.status,late=mail.late,inboxes=inboxes}
            end
        end
        emit("accountUpdate",result)
    end
    local function fetch(key,mode)
        -- Calendar and Mail on this Mac are cheap. A connector asks a server over the
        -- network, and every sync costs it requests, so it runs every 15 minutes.
        local gap=key=="connector" and 900 or (snapshot[key].status=="error" or snapshot[key].late) and 30 or 180
        if active[key] or (not mode and os.time()-(last[key] or 0)<gap) then return end
        -- Drain stdout while EventKit is running. Long invitation notes can
        -- otherwise fill the pipe before osascript can exit.
        local chunks={}
        local function collect(_,out)
            chunks[#chunks+1]=out
            return true
        end
        local guard
        local function done(code,out)
            chunks[#chunks+1]=out
            active[key]=nil
            if guard then guard:stop() end
            last[key]=os.time()
            local result=code==0 and hs.json.decode(table.concat(chunks)) or nil
            if key=="connector" then
                result=result or {status="offline"}
                failures=result.status and failures+1 or 0
                -- One failed refresh must not empty the calendar. Keep the last good copy.
                external={status=result.status,events=result.events or external and external.events,
                    inbox=result.inbox or external and external.inbox,
                    mail=(result.inbox or external and external.mail) and true or nil,
                    at=result.events and os.time() or external and external.at}
                save()
            else
                local new,old=result and result[key] or {status="error"},snapshot[key]
                -- One failed read must not empty the list. Keep the last good one.
                if new.status=="error" and old.status=="ready" then old.late=true else snapshot[key]=new end
            end
            publish()
        end
        local task
        if key=="connector" then
            -- A private script beside local.lua. It gets the address on stdin.
            local python=(bridge.connector.python or "/usr/bin/python3"):gsub("^~",os.getenv("HOME"))
            task=hs.task.new(python,done,collect,{"-I","-B",root..bridge.connector.script})
        else
            task=hs.task.new("/usr/bin/osascript",done,collect,{"-l","JavaScript",assets.."accounts.js",mode or "refresh",key})
        end
        active[key]=task
        task:setInput((key=="connector" and bridge.email or hs.json.encode(accounts)).."\n")
        if key~="connector" then
            if not snapshot[key].status then snapshot[key]={status="loading"};publish() end
            guard=hs.timer.doAfter(limit,function() if active[key]==task then task:terminate() end end)
        end
        if not task:start() then done(1,"")
        elseif key=="connector" and (not external or external.status=="loading" or external.reading) then publish() end
    end
    return function(mode)
        fetch("calendar",mode)
        fetch("mail",mode)
        if not bridge then return end
        -- Retry a failure after 15, 30 and 60 minutes, and then every hour. A server
        -- that stopped answering is not helped by more questions. Never repeat a
        -- refused sign-in alone: that can lock the account.
        local status=external and external.status
        local wait=math.min(3600,900*2^math.max(0,failures-1))
        if mode or not status or status=="loading" or (status~="signin" and os.time()-(last.connector or 0)>=wait) then
            fetch("connector",mode)
        end
    end
end
