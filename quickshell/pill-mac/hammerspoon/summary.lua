-- Count non-merge commits and text line changes without blocking the UI.
return function(repos, request, jobs, send)
    local result={period=request.period, rows={}, pending=#repos}
    send(result)
    for _,dir in ipairs(repos) do
        local args={"-C",dir,"log","--no-merges","--format=commit %ct","--numstat"}
        if request.since>0 then table.insert(args,"--since=@"..math.floor(request.since)) end
        -- Read in pieces: git stops and waits once 64 KB are not read.
        local chunks,task={}
        local function finish(code,out)
            jobs[task]=nil
            out=table.concat(chunks)..(out or "")
            local row={name=dir:match("([^/]+)/?$"), count=0, added=0, removed=0, failed=code~=0}
            for line in out:gmatch("[^\n]+") do
                if line:match("^commit %d+$") then row.count=row.count+1 end
                local a,b=line:match("^(%d+)\t(%d+)\t")
                if a then row.added=row.added+tonumber(a); row.removed=row.removed+tonumber(b) end
            end
            table.insert(result.rows,row)
            result.pending=result.pending-1
            send(result)
        end
        task=hs.task.new("/usr/bin/git",finish,function(_,out) chunks[#chunks+1]=out or "";return true end,args)
        jobs[task]=true
        if not task:start() then finish(1,"") end
    end
end
