-- Only pass encoded JSON into a fixed expression on the dedicated local server.
return function(root,jobs)
    local client="/opt/homebrew/bin/emacsclient"
    if not hs.fs.attributes(client) then client="/usr/local/bin/emacsclient" end
    local starting=false
    return function(req,callback)
        local function finish(value)
            if not value and not req.passive then hs.alert.show("Emacs unavailable or task changed. Check your Org file and refresh.") end
            callback(value)
        end
        local function run(attempt)
            local task
            local expr='(pill-request "'..hs.base64.encode(hs.json.encode(req))..'")'
            task=hs.task.new(client,function(code,out,err)
                jobs[task]=nil
                local encoded=out:match('"([%w+/=]+)"')
                if code==0 and encoded then
                    local ok,result=pcall(hs.json.decode,hs.base64.decode(encoded))
                    return finish(ok and result)
                end
                if req.passive then return finish(nil) end
                if code~=0 and attempt==0 and not starting and not (err or ""):find("ERROR") then
                    starting=true
                    local launch
                    launch=hs.task.new("/usr/bin/open",function() jobs[launch]=nil end,
                        {"-gn","/Applications/Emacs.app","--args","-Q","-l",root.."../emacs/pill.el"})
                    jobs[launch]=true
                    launch:start()
                    local cooldown
                    cooldown=hs.timer.doAfter(12,function() starting=false;jobs[cooldown]=nil end)
                    jobs[cooldown]=true
                end
                if starting and attempt<20 and not (err or ""):find("ERROR") then
                    local wait
                    wait=hs.timer.doAfter(.5,function() jobs[wait]=nil;run(attempt+1) end)
                    jobs[wait]=true
                else finish(nil) end
            end,{"-s","pill","-e",expr})
            if not task or not task:start() then return finish(nil) end
            jobs[task]=true
        end
        run(0)
    end
end
