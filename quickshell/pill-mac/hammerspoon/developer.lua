-- Compare successive snapshots. Never perform an agent's requested action.
return function(notify)
    local previous={}
    return function(snapshot)
        if not snapshot then return end
        local current={}
        for _,item in ipairs(snapshot.items or {}) do
            local key=item.ws.."\0"..item.name
            local status=item.status
            local old=previous[key]
            current[key]=status
            local title
            if status=="blocked" and old~="blocked" then title="Decision needed"
            elseif status=="stopped" and old=="running" then title="Build stopped"
            elseif status=="ready" and (old=="busy" or old=="blocked") then title="Agent ready" end
            if title then notify(title,item.name,"Emacs",nil,item.ws) end
        end
        previous=current
    end
end
