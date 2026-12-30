-- Habits the usage record suggests. Once a day, after 09:00, the finder in usage_report.py
-- reads the record and the Pill tells you what it found. You rename, track or dismiss each
-- one in Tools > Habits. Dismissed hints never come back.
return function(hs,root,notify,names)
    local api={}
    local function get(k) local v=hs.settings.get(k) return type(v)=="table" and v or {} end
    local function has(set,id) for _,v in ipairs(set) do if v==id then return true end end end
    function api.list()
        local gone,taken,out=get("pill.hintsGone"),{},{}
        for _,n in ipairs(names()) do taken[tostring(n):lower()]=true end
        for _,h in ipairs(get("pill.hints")) do
            if not has(gone,h.id) and not taken[h.name:lower()] then out[#out+1]=h end
        end
        return out
    end
    function api.dismiss(id)
        local gone=get("pill.hintsGone")
        if not has(gone,id) then gone[#gone+1]=id; hs.settings.set("pill.hintsGone",gone) end
    end
    local function tell()
        local told,fresh,shown=get("pill.hintsTold"),{},api.list()
        for _,h in ipairs(shown) do if not has(told,h.id) then fresh[#fresh+1]=h;told[#told+1]=h.id end end
        if #fresh==0 then return end
        hs.settings.set("pill.hintsTold",told)
        local text={}
        for i,h in ipairs(fresh) do if i<=3 then text[#text+1]=h.name end end
        if #fresh>3 then text[#text+1]="+"..(#fresh-3) end
        notify("Habits found",table.concat(text," · "),nil,nil,nil,nil,{kind="habits",page="tools",tool="Habits",key="habits",stay=15})
    end
    function api.find(force)
        local today=os.date("%Y-%m-%d")
        if not force and (tonumber(os.date("%H"))<9 or hs.settings.get("pill.hintsAt")==today) then return end
        hs.settings.set("pill.hintsAt",today)
        local task
        task=hs.task.new("/usr/bin/python3",function(code,out)
            if code~=0 then return end
            local found={}
            for line in (out or ""):gmatch("[^\n]+") do
                local id,name,why=line:match("^(.-)\t(.-)\t(.*)$")
                if id then found[#found+1]={id=id,name=name,why=why} end
            end
            hs.settings.set("pill.hints",found)
            tell()
        end,{"-I","-B",root.."usage_report.py","--hints"})
        if task:start() then hs.timer.doAfter(60,function() if task:isRunning() then task:terminate() end end) end
    end
    return api
end
