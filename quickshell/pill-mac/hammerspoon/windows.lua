-- Window IDs can be recycled. Validate both process and bundle before acting.
return function(hs,ids)
    local targets,art,original={},{},{}
    local function scan()
        targets={}
        local rows,extras,groups={},{},{}
        for i,id in ipairs(ids) do groups[id]=i end
        if not hs.accessibilityState() then return rows,extras end
        local spaces=hs.spaces.spacesForScreen(hs.screen.primaryScreen()) or {}
        local front=hs.window.focusedWindow and hs.window.focusedWindow()
        local used=front and front:id()
        for _,win in ipairs(hs.window.filter.default:getWindows()) do
            local app,id=win:application(),win:id()
            local bundle=app and app:bundleID()
            if id and bundle and win:isStandard() then
                if not groups[bundle] then
                    if not art[bundle] then
                        local image=hs.image.imageFromAppBundle(bundle)
                        art[bundle]=image and image:setSize({w=64,h=64}):encodeAsURLString() or ""
                    end
                    extras[#extras+1]={name=app:name(),icon=art[bundle],bundle=bundle}
                    groups[bundle]=#ids+#extras
                end
                local memberships=hs.spaces.windowSpaces(id) or {}
                local desktop="Other display"
                for n,space in ipairs(spaces) do
                    if space==memberships[1] then desktop=(hs.spaces.spaceType and hs.spaces.spaceType(space)=="fullscreen" and "Full screen " or "Desktop ")..n end
                end
                if #memberships>1 then desktop="All desktops" end
                targets[id]={pid=app:pid(),bundle=bundle}
                rows[#rows+1]={id=id,app=groups[bundle],title=win:title() or "",desktop=desktop,
                    spaces=memberships,minimized=win:isMinimized(),active=id==used,restore=original[id]~=nil}
            end
        end
        for id,old in pairs(original) do
            if not targets[id] or old.pid~=targets[id].pid then original[id]=nil end
        end
        return rows,extras
    end
    local function act(id,verb,destination)
        local target=targets[id]
        if not target then return false end
        for _,w in ipairs(hs.window.filter.default:getWindows()) do
            if w:id()==id then
                local app=w:application()
                if not app or app:pid()~=target.pid or app:bundleID()~=target.bundle then return false end
                if verb=="move" then
                    local spaces=hs.spaces.spacesForScreen(hs.screen.primaryScreen()) or {}
                    for _,space in ipairs(spaces) do
                        if space==destination and hs.spaces.spaceType(space)=="user" and not w:isFullScreen() then
                            return hs.spaces.moveWindowToSpace(id,space)
                        end
                    end
                    return false
                elseif verb=="minimize" then
                    if w:isMinimized() then w:unminimize() else w:minimize() end
                    return true
                elseif verb=="maximize" then
                    if w:isFullScreen() then return false end
                    if original[id] then
                        w:setFrame(original[id].frame);original[id]=nil
                    else
                        original[id]={frame=w:frame(),pid=app:pid()};w:maximize()
                    end
                    return true
                elseif not verb then
                    if w:isMinimized() then w:unminimize() end
                    return w:focus()~=nil
                end
            end
        end
        return false
    end
    return scan,act
end
