-- Live Firefox index and per-Space selection. Only labels go to WebKit.
local outlook=dofile(debug.getinfo(1,"S").source:sub(2):match("(.*/)").."outlook.lua")
return function(hs,config,jobs)
    local dir=config.firefoxDirectory or os.getenv("HOME").."/Library/Application Support/Firefox Workspaces"
    local choices=hs.settings.get("pill.desktopAccounts") or {}
    local contexts=config.contexts or {}
    local api={tabs={},status="loading"}
    local pending,targets={},{}
    local defaults={}
    local n=0
    if config.contexts and not config.headless and hs.accessibilityState() then
        for _,id in ipairs(hs.spaces.spacesForScreen(hs.screen.primaryScreen()) or {}) do
            if hs.spaces.spaceType(id)=="user" then
                n=n+1
                defaults[id]=contexts[n]
            end
        end
    end
    function api.context(id)
        local name=choices[tostring(id)]
        if name==nil then return defaults[id] end
        for _,c in ipairs(contexts) do if c.name==name then return c end end
    end
    function api.assign(id,c)
        choices[tostring(id)]=c and c.name or ""
        hs.settings.set("pill.desktopAccounts",choices)
    end
    function api.webmail(label,open)
        for _,account in ipairs(config.accounts or {}) do
            if account.label==label and account.web and account.web.mail then
                if open then open(label,account.web.mail) end
                return true
            end
        end
        return false
    end
    local function mailRank(tab,route,containers,label)
        local url=(tab.url or ""):lower()
        local prefix=outlook(config,label)
        local tail=prefix and url:sub(1,#prefix)==prefix and url:sub(#prefix+1) or nil
        local container=tail and route.outlookContainer or route.container
        if container and tostring(tab.container)~=tostring(containers[container] or container) then return 0 end
        if url:match("^https://mail%.google%.com/mail/") then return 1 end
        if tail=="" then return 1 end
        if tail and (tail=="#path=/mail" or tail:match("^#path=/mail[/&?]")) then return 2 end
        return 0
    end
    function api.read(done)
        if not config.contexts or config.headless then return end
        table.insert(pending,done)
        if #pending>1 then return end
        local chunks,task={}
        local function complete(code,out)
            if task then jobs[task]=nil end
            chunks[#chunks+1]=out or ""
            local encoded=table.concat(chunks)
            local state=code==0 and hs.json.decode(hs.base64.decode(encoded) or "")
            if not state or not state.ok then
                api.status="offline"
                local callbacks=pending
                pending={}
                for _,f in ipairs(callbacks) do f() end
                return
            end
            api.status=state and state.ok and "ready" or "offline"
            api.tabs,targets={},{}
            local best,containers={},{}
            for _,c in ipairs(state.containers or {}) do containers[c.name]=c.id end
            for _,win in ipairs(state and state.windows or {}) do
                for _,tab in ipairs(win.tabs or {}) do
                    for _,ctx in ipairs(contexts) do
                        local route=(config.firefoxRoutes or {})[ctx.account]
                        if route and route.workspace==tab.workspace then
                            local title=tab.title or tab.displayName or "Untitled"
                            local rank=mailRank(tab,route,containers,ctx.account)
                            local current=best[ctx.account]
                            local row={id=tab.id,title=title,account=ctx.account,mail=false,selected=win.front and tab.selected}
                            if rank>0 and (not current or rank>current.rank or (rank==current.rank and row.selected)) then
                                if current then current.row.mail=false end
                                row.mail=true
                                best[ctx.account]={rank=rank,row=row}
                            end
                            targets[tab.id]={title=title,url=tab.url,workspace=ctx.name,selected=win.front and tab.selected}
                            table.insert(api.tabs,row)
                        end
                    end
                end
            end
            local callbacks=pending
            pending={}
            for _,f in ipairs(callbacks) do f() end
        end
        -- Encoding avoids splitting UTF-8 titles across task read boundaries.
        task=hs.task.new("/bin/bash",complete,function(_,out) chunks[#chunks+1]=out;return true end,
            {"-c",[[set -o pipefail; "$1" --profile "$2" --timeout 3 state | /usr/bin/base64]],"pill",dir.."/ffws",dir.."/Profile"})
        if task then jobs[task]=true end
        if not task or not task:start() then complete(1,"") end
    end
    -- Use Sine's global tab picker. The IPC move command changes routing flags.
    local function match(app,t)
        local w=app:mainWindow()
        if not w then return end
        local tree=hs.axuielement.windowElement(w)
        local group=(tree.AXChildren or {})[1]
        if not group then return end
        for _,panel in ipairs(group.AXChildren or {}) do
            if panel.AXRole=="AXGroup" then
                for _,list in ipairs(panel.AXChildren or {}) do
                    if list.AXRole=="AXList" then
                        for _,row in ipairs(list.AXChildren or {}) do
                            local fields=row.AXChildren or {}
                            local function text(field)
                                local child=field and (field.AXChildren or {})[1]
                                return child and child.AXValue or ""
                            end
                            local meta=text(fields[2])
                            if text(fields[1])==t.title and meta:find(t.workspace,1,true)
                                and t.url and meta:sub(-#t.url)==t.url then return row end
                        end
                    end
                end
            end
        end
    end
    local selecting=false
    function api.focus(id)
        local app=hs.application.get("org.mozilla.firefox")
        local target=targets[id]
        if not app or not target or selecting then return end
        selecting=true
        local function later(s,fn)
            local timer
            timer=hs.timer.doAfter(s,function() jobs[timer]=nil;fn() end)
            jobs[timer]=true
        end
        local function finish()
            api.read(function()
                selecting=false
                if not (targets[id] and targets[id].selected) then
                    hs.alert.show("Could not select that tab. Refresh Windows and try again.")
                end
            end)
        end
        api.read(function()
            local t=targets[id]
            if not t or t.url~=target.url or t.workspace~=target.workspace then
                selecting=false;hs.alert.show("Tab changed. Reopen Windows.");return
            end
            if t.selected then app:activate();selecting=false;return end
            hs.eventtap.keyStroke({"ctrl","shift"},"f",10000,app)
            local attempts=0
            local function select()
                attempts=attempts+1
                local row=match(app,t)
                if row and row:performAction("AXPress") then app:activate();later(.45,finish)
                elseif attempts<5 then later(.16,select)
                else hs.eventtap.keyStroke({},"escape",10000,app);finish() end
            end
            later(.22,select)
        end)
    end
    return api
end
