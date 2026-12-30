-- On recent macOS, WindowManager owns the Mission Control accessibility tree.
-- Older Hammerspoon versions only search the Dock.
return function(hs)
    local wait, launch
    local function child(node, identifier)
        for _,item in ipairs(node and node.AXChildren or {}) do
            if item.AXIdentifier==identifier then return item end
        end
    end
    return function(value)
        local target=math.tointeger(value)
        if not target or target==hs.spaces.focusedSpace() then return end
        local manager=hs.application.get("com.apple.WindowManager")
        if not manager or hs.host.operatingSystemVersion().major<27 then
            local ok,err=hs.spaces.gotoSpace(target)
            if not ok then hs.alert.show(err or "Desktop unavailable") end
            return
        end
        local screen=hs.screen.primaryScreen()
        local tree=hs.axuielement.applicationElement(manager)
        if wait then wait:stop() end
        launch=hs.task.new("/usr/bin/open",nil,{"-a","Mission Control"})
        if not launch:start() then hs.alert.show("Could not open Mission Control");return end
        local attempts=0
        wait=hs.timer.doEvery(.1,function()
            attempts=attempts+1
            for _,display in ipairs(tree.AXChildren or {}) do
                if display.AXIdentifier=="mc.display" and display.AXDisplayID==screen:id() then
                    local list=child(child(display,"mc.spaces"),"mc.spaces.list")
                    local buttons=list and list.AXChildren or {}
                    local ids=hs.spaces.spacesForScreen(screen) or {}
                    if #buttons==#ids then
                        for index,id in ipairs(ids) do
                            if id==target and buttons[index]:performAction("AXPress") then
                                wait:stop()
                                return
                            end
                        end
                    end
                end
            end
            if attempts>=20 then
                wait:stop()
                hs.alert.show("Select the desktop in Mission Control")
            end
        end)
    end
end
