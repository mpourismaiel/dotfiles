-- Mirror visible notification banners. Never open or dismiss a macOS notification.
return function(receive)
    local seen={}
    local function inspect(node,depth)
        if not node or depth>10 then return end
        if node.AXSubrole=="AXNotificationCenterBanner" then
            local id=node.AXIdentifier
            if id and seen[id] then return end
            local lines={}
            local function collect(parent,level)
                for _,v in ipairs(parent.AXChildren or {}) do
                    if v.AXRole=="AXStaticText" and type(v.AXValue)=="string" and v.AXValue~="" then
                        lines[#lines+1]=v.AXValue
                    elseif level<4 and v.AXRole~="AXButton" then collect(v,level+1) end
                end
            end
            collect(node,0)
            if #lines==0 then return end
            local description=node.AXAttributedDescription
            if description and type(description)~="string" then description=description:getString() end
            local app=description and description:match("^([^,]+),")
            if not id then
                local fingerprint=(app or "")..table.concat(lines,"|")
                if seen[fingerprint] and os.time()-seen[fingerprint]<8 then seen[fingerprint]=os.time();return end
                seen[fingerprint]=os.time()
                id=hs.host.uuid()
            end
            seen[id]=os.time()
            receive(lines[1],table.concat(lines," · ",2),app or "macOS",id,nil,"macOS")
            return
        end
        for _,child in ipairs(node.AXChildren or {}) do inspect(child,depth+1) end
    end
    local function poll()
        local app=hs.application.get("com.apple.notificationcenterui")
        if not app then return end
        for _,win in ipairs(hs.axuielement.applicationElement(app).AXWindows or {}) do
            if win.AXSubrole=="AXSystemDialog" or win.AXSubrole=="AXNotificationCenterBanner" then inspect(win,0) end
        end
        for id,t in pairs(seen) do if os.time()-t>3600 then seen[id]=nil end end
    end
    return hs.timer.doEvery(.45,function()
        local ok=pcall(poll)
        if not ok then hs.printf("Pill could not inspect a notification banner") end
    end)
end
