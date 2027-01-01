-- Focus is local to the Pill. Keep the inbox intact when banners are quiet.
return function(hs,overlay,icon)
    local api={}
    local key="pill.focusMode"
    local mode=hs.settings.get(key) or {}
    function api.close() if overlay then overlay.close() end end
    function api.state()
        if mode.ends and mode.ends<=os.time() then
            mode={}
            hs.settings.clear(key)
        end
        return mode
    end
    function api.set(value)
        local minutes=tonumber(value.minutes)
        if value.kind=="off" then mode={}
        elseif ({quiet=true,meetings=true,workspace=true})[value.kind] and
            (minutes==25 or minutes==50 or minutes==90 or minutes==0) then
            mode={kind=value.kind,ends=minutes>0 and os.time()+60*minutes or nil}
        else return end
        hs.settings.set(key,mode)
        api.close()
    end
    function api.allowed(item,account,current)
        local kind=api.state().kind
        if kind=="quiet" then return false end
        if kind=="meetings" then return item.kind=="meeting" end
        if kind=="workspace" then return current~=nil and account==current end
        return true
    end
    function api.place(height) if overlay then overlay.place(height) end end
    function api.contains(point) return overlay and overlay.contains(point) or false end
    function api.visible() return overlay and overlay.visible() or false end
    function api.show(item,height)
        overlay.place(height)
        local shown={icon=item.app~="Pill" and icon(item.app) or nil}
        for _,k in ipairs({"id","app","kind","title","text","button","stay","keep","key","start","lead","tasks","more","no","mock"}) do shown[k]=item[k] end
        overlay.alert(shown)
    end
    return api
end
