-- Watches for the person at the Mac while a live test runs. Loaded by live in lib.sh.
-- Every event names the process that made it. A test posts through Hammerspoon, so
-- its own clicks, keys and pointer moves carry our number and any other is someone's.
return function(hs,flag)
    local event=hs.eventtap.event
    local kinds,about=event.types,event.properties
    local names={}
    for _,k in ipairs({"mouseMoved","leftMouseDown","rightMouseDown","otherMouseDown","leftMouseDragged","rightMouseDragged","scrollWheel","keyDown"}) do names[kinds[k]]=k end
    local list={}
    for kind in pairs(names) do list[#list+1]=kind end
    if pill.liveTap then pill.liveTap:stop() end
    local tap
    tap=hs.eventtap.new(list,function(e)
        local from=e:getProperty(about.eventSourceUnixProcessID)
        if from==hs.processInfo.processID then return false end
        local name=names[e:getType()]
        -- Placing the pointer can be followed by a move of no distance.
        if name=="mouseMoved" and e:getProperty(about.mouseEventDeltaX)==0 and e:getProperty(about.mouseEventDeltaY)==0 then return false end
        -- The file is gone once the test has ended. Then there is nothing to stop.
        local f=io.open(flag,"r+")
        if f then f:write(name," from process ",tostring(from),"\n");f:close() end
        tap:stop()
        return false
    end)
    pill.liveTap=tap:start()
    pill.testing=flag -- The usage record waits while this file is there.
    print(tap:isEnabled() and "watching" or "blind")
end
