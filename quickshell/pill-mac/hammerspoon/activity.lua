return function(root,config,jobs,send)
    local cache,waiting={},{}
    return function(request)
        local pulls=request.pulls and config.githubOwner
        local key=(pulls and "prs:" or "git:")..tostring(request.since)
        local function publish(rows,err)
            send(pulls and "pullReport" or "report",{period=request.period,rows=rows,pending=not rows and not err,error=err})
        end
        if not request.force and cache[key] and os.time()-cache[key].time<300 then
            return publish(cache[key].rows)
        end
        publish()
        if waiting[key] then return end
        local chunks,task={}
        local function finish(code,out)
            waiting[key]=nil
            if task then jobs[task]=nil end
            chunks[#chunks+1]=out or ""
            local rows=code==0 and hs.json.decode(table.concat(chunks))
            if rows then cache[key]={time=os.time(),rows=rows} end
            publish(rows or nil,not rows)
        end
        task=hs.task.new("/usr/bin/python3",finish,function(_,out)
            chunks[#chunks+1]=out;return true
        end,{"-B",root..(pulls and "pulls.py" or "activity.py")})
        if not task then return finish(1) end
        task:setInput(hs.json.encode({owner=config.githubOwner,authors=config.authors,roots=config.projectRoots,since=request.since}).."\n")
        jobs[task]=true;waiting[key]=true
        if not task:start() then finish(1) end
    end
end
