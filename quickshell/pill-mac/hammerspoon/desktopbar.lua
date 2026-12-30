-- emaqs-style bottom surface. Mac Spaces and Emacs perspectives stay independent.
return function(html,apps,scan,focus,switch,isPrivate,editor,workspace,icons,openAccount)
    local port=hs.webview.usercontent.new("desktops")
    local view=hs.webview.new({x=0,y=0,w=44,h=20},{},port)
    view:windowStyle({"borderless"}):transparent(true):shadow(false):allowTextEntry(true)
        :allowNewWindows(false):level(hs.drawing.windowLevels.status+1)
        :behaviorAsLabels({"canJoinAllSpaces","fullScreenAuxiliary","stationary"})
    local bar={view=view,port=port,mode="tab"}
    local ready=false
    local function place(w,h)
        local f=hs.screen.primaryScreen():frame()
        w,h=math.min(w,f.w),math.min(h,f.h)
        view:frame({x=f.x+(f.w-w)/2,y=f.y+f.h-h,w=w,h=h})
    end
    -- Everything the open deck can show, so pointing at a desktop needs no wait.
    local function contents(desks,accounts)
        local rows,extras=scan()
        local byId={}
        for _,desk in ipairs(desks) do byId[desk.id]=desk;desk.windows,desk.icons={},{} end
        local seen={}
        for _,row in ipairs(rows) do
            local extra=extras[row.app-#apps] or {}
            local icon,name=icons[row.app] or extra.icon or "",apps[row.app] or extra.name
            for _,id in ipairs(row.spaces) do
                local desk=byId[id]
                if desk then
                    table.insert(desk.windows,{id=row.id,title=row.title,app=name,icon=icon})
                    if icon~="" and not seen[id..":"..row.app] then
                        seen[id..":"..row.app]=true
                        table.insert(desk.icons,icon)
                    end
                end
            end
        end
        for account,about in pairs(accounts) do
            about.webmail=openAccount and workspace.webmail(account) and true or false
            about.tabs={}
            for _,tab in ipairs(workspace.tabs) do
                if tab.account==account then table.insert(about.tabs,tab) end
            end
        end
    end
    local function draw(mode,selected)
        if not ready then return end
        local screen=hs.screen.primaryScreen()
        local active=hs.spaces.focusedSpace()
        local private=isPrivate()
        local inboxes={}
        if not private then
            for _,inbox in ipairs((workspace.mail or {}).inboxes or {}) do inboxes[inbox.label]=inbox end
        end
        local desks,accounts,named={},{},{}
        for i,id in ipairs(hs.spaces.spacesForScreen(screen) or {}) do
            local context=not private and workspace.context(id)
            local desk={id=id,active=id==active,name=context and context.name or (hs.spaces.spaceType(id)=="user" and "Desktop " or "Full screen ")..i}
            desk.full=hs.spaces.spaceType(id)~="user" or nil
            -- Two desktops of one workspace get numbers, and one unread count.
            if context then
                named[context.name]=(named[context.name] or 0)+1
                if named[context.name]>1 then desk.name=context.name.." "..named[context.name] end
            end
            if context and context.account then
                local inbox=inboxes[context.account]
                desk.account=context.account
                -- "recent" inboxes list the newest letters and have no unread count.
                if inbox and not inbox.recent and (inbox.unread or 0)>0 and not accounts[context.account] then desk.unread=inbox.unread end
                accounts[context.account]={mail=inbox}
            end
            desks[#desks+1]=desk
        end
        bar.mode=mode
        if mode=="tab" then
            if hs.spaces.spaceType(active)=="fullscreen" then view:hide();return end
            place(#desks*17+58,20)
        else
            if not private then contents(desks,accounts) end
            for _,desk in ipairs(desks) do
                if desk.full and desk.windows and desk.windows[1] then desk.name=desk.windows[1].app or desk.name end
            end
            -- As tall as the longest list, so pointing around never resizes it.
            local most=3
            for _,desk in ipairs(desks) do
                local about=accounts[desk.account]
                most=math.max(most,#(desk.windows or {})//(about and 1 or 2),about and #(about.tabs or {}) or 0,about and about.mail and #(about.mail.messages or {}) or 0)
            end
            place(math.max(700,math.min(1000,#desks*150+26)),math.min(most,5)*31+142)
        end
        view:evaluateJavaScript("draw("..hs.json.encode({mode=mode,desks=desks,accounts=next(accounts) and accounts or nil,
            selected=selected or active,private=private,editor=editor~=nil})..")")
        view:show()
    end
    local function perspectives(ws)
        if not editor or isPrivate() then return end
        local mode=ws and "buffers" or "editor"
        bar.mode=mode
        editor({action=ws and "buffers" or "list",ws=ws},function(data)
            if bar.mode~=mode or isPrivate() then return end
            if not data then return draw("tab") end
            local model={mode=mode,name=ws,data=data}
            place(ws and 560 or 700,ws and 420 or 150)
            view:evaluateJavaScript("draw("..hs.json.encode(model)..")")
        end)
    end
    function bar.look(value)
        bar.surface=value
        if ready then view:evaluateJavaScript("setLook("..hs.json.encode(value)..")") end
    end
    function bar.reset() bar.selected=nil; draw("tab") end
    function bar.spaceChanged()
        -- After a switch from the deck, it stays open on the desktop you reached.
        if bar.mode=="deck" and bar.selected==hs.spaces.focusedSpace() then draw("deck",bar.selected)
        else bar.reset() end
    end
    port:setCallback(function(msg)
        local m=msg.body or msg
        if m.action=="ready" then ready=true;if bar.surface then bar.look(bar.surface) end;draw("tab")
        elseif m.action=="webmail" and openAccount and not isPrivate() and bar.mode=="deck" then
            local ctx=workspace.context(m.id)
            if ctx then draw("tab");workspace.webmail(ctx.account,openAccount) end
        elseif m.action=="tabFocus" and not isPrivate() then
            draw("tab");workspace.focus(m.id)
        elseif m.action=="editor" then perspectives()
        elseif m.action=="buffers" then perspectives(m.id)
        elseif m.action=="visit" and editor and not isPrivate() then
            draw("tab")
            editor({action=m.id.action or (m.id.name and "buffer" or "switch"),ws=m.id.ws,name=m.id.name},function()end)
        elseif m.action=="focus" and not isPrivate() then
            draw("tab")
            if not focus(m.id) then hs.alert.show("Window no longer available") end
        elseif m.action=="tab" then bar.reset()
        elseif m.action=="switch" or m.action=="deck" then
            if m.action=="switch" then switch(m.id) end
            bar.selected=m.id or hs.spaces.focusedSpace()
            draw("deck",bar.selected)
            if not isPrivate() then
                workspace.read(function()
                    if bar.mode=="deck" and not isPrivate() then draw("deck",bar.selected) end
                end)
            end
        end
    end)
    local t=hs.eventtap.event.types
    bar.outside=hs.eventtap.new({t.leftMouseDown,t.rightMouseDown},function(event)
        if bar.mode~="tab" then
            local p,f=event:location(),view:frame()
            if p.x<f.x or p.x>f.x+f.w or p.y<f.y or p.y>f.y+f.h then
                bar.dismiss=hs.timer.doAfter(0,bar.reset)
            end
        end
        return false
    end):start()
    view:html(html)
    function bar.stop()
        bar.outside:stop()
        if bar.dismiss then bar.dismiss:stop() end
        view:delete()
    end
    return bar
end
