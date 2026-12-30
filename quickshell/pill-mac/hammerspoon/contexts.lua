-- Resolve the workspace number at click time. Send shortcuts only to Firefox.
return function(hs,config,jobs,finish)
    local root=config.firefoxDirectory or os.getenv("HOME").."/Library/Application Support/Firefox Workspaces"
    local busy=false
    local function state(callback)
        local chunks,task={}
        task=hs.task.new(root.."/ffws",function(code,out)
            jobs[task]=nil
            chunks[#chunks+1]=out
            callback(code==0 and hs.json.decode(table.concat(chunks)) or nil)
        end,function(_,out) chunks[#chunks+1]=out;return true end,
        {"--profile",root.."/Profile","state"})
        if not task then callback(nil);return end
        jobs[task]=true
        if not task:start() then jobs[task]=nil;callback(nil) end
    end
    return function(i)
        local context=(config.contexts or {})[i]
        local route=context and (config.firefoxRoutes or {})[context.account]
        if busy or not route then return end
        busy=true
        local function done(ok)
            busy=false
            finish(ok and context or nil)
        end
        local function resolve(snapshot,verify)
            if not snapshot or not snapshot.ok then return done(false) end
            for n,w in ipairs(snapshot.workspaces) do
                if (w.id==route.workspace or w.name==route.workspace) and n<=9 then
                    for _,win in ipairs(snapshot.windows) do
                        if win.front and win.activeWorkspace==w.id then return done(true) end
                    end
                    if verify then return done(false) end
                    local app=hs.application.get("org.mozilla.firefox")
                    if not app or not hs.accessibilityState() then return done(false) end
                    hs.eventtap.keyStroke({"ctrl","shift"},tostring(n),10000,app)
                    jobs.contextDelay=hs.timer.doAfter(.45,function()
                        jobs.contextDelay=nil
                        state(function(new)resolve(new,true)end)
                    end)
                    return
                end
            end
            done(false)
        end
        state(function(s)resolve(s,false)end)
    end
end
