-- Keep the URL out of argv. A failed workspace request must never reopen
-- under another identity. Return the chooser to retain it while it is visible.
local outlook=dofile(debug.getinfo(1,"S").source:sub(2):match("(.*/)").."outlook.lua")
return function(hs,config,jobs,onOpened)
    local routes=config.firefoxRoutes
    local directory=config.firefoxDirectory or os.getenv("HOME").."/Library/Application Support/Firefox Workspaces"
    local pending,chooser
    local function route(label,url,dryRun,done)
        local mapping=routes and routes[label]
        if not mapping or not mapping.workspace or not mapping.container then return false end
        local container=mapping.container
        local prefix=outlook(config,label)
        if mapping.outlookContainer and prefix and url:lower():sub(1,#prefix)==prefix then
            container=mapping.outlookContainer
        end
        local op={op="open",workspace=mapping.workspace,container=container,urls={url},load=true}
        local request={focus=not dryRun,dryRun=dryRun,ops={op}}
        local task
        task=hs.task.new(directory.."/ffws",function(code,out)
            jobs[task]=nil
            pending=nil
            local result=code==0 and hs.json.decode(out)
            done(result and result.ok==true or false)
        end,{"--profile",directory.."/Profile","apply","-"})
        if not task then return false end
        task:setInput(hs.json.encode(request))
        jobs[task]=true
        pending=task
        if task:start() then return true end
        jobs[task]=nil
        pending=nil
        return false
    end
    local function open(label,url,dryRun,callback)
        if type(url)~="string" or not url:match("^https://[%w%.%-]+/") or url:find("[%s%c]") then return false end
        if pending then return false end
        if dryRun then return route(label,url,true,callback) end
        if not routes then
            if hs.urlevent.openURL(url) then onOpened() else hs.alert.show("Could not open link") end
            return true
        end
        if not routes[label] then
            local choices={}
            for name in pairs(routes) do table.insert(choices,{text=name,subText="Open in Firefox workspace"}) end
            chooser=hs.chooser.new(function(choice)
                chooser=nil
                if choice then open(choice.text,url) end
            end)
            chooser:choices(choices):placeholderText("Choose the account for this link"):show()
            return true
        end
        local function finish(ok)
            if not ok then
                hs.alert.show("Could not open in "..label..". Check Firefox and the workspace mapping.")
                return
            end
            onOpened()
            local app=hs.application.get("org.mozilla.firefox")
            if app then app:activate() end
        end
        if not route(label,url,false,finish) then finish(false) end
        return true
    end
    return open
end
