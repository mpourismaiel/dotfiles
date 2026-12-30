-- Watch volume, brightness, desktop, keyboard and power for the change strip.
return function(hs,show,busy)
    local api={}
    local function sound()
        local d=hs.audiodevice.defaultOutputDevice()
        return d and d:volume(),d and d:muted() or false,d and d:uid()
    end
    local volume,muted,device=sound()
    local light=hs.brightness.get()
    -- One light poll covers device changes, media keys and Control Center.
    api.timer=hs.timer.doEvery(.35,function()
        local v,m,d=sound()
        if d==device and v and volume and (math.abs(v-volume)>=1 or m~=muted) and not busy("volume") then
            show({kind="volume",icon=m and "muted" or "volume",level=v,muted=m})
        end
        volume,muted,device=v,m,d
        local b=hs.brightness.get()
        -- Ambient light moves brightness in tiny steps. Keys move it by six or more.
        if b and light and math.abs(b-light)>=4 and not busy("brightness") then show({kind="brightness",level=b}) end
        light=b
    end)
    hs.keycodes.inputSourceChanged(function()
        show({kind="keyboard",text=hs.keycodes.currentMethod() or hs.keycodes.currentLayout()})
    end)
    local source=hs.battery.powerSource()
    function api.power()
        local now=hs.battery.powerSource()
        if now~=source then source=now;show({kind="power",text=now=="AC Power" and "Plugged in" or "On battery"}) end
    end
    local space=hs.spaces.focusedSpace()
    function api.space()
        local now=hs.spaces.focusedSpace()
        if now==space then return end
        space=now
        local ids=hs.spaces.spacesForScreen(hs.screen.mainScreen()) or {}
        for i,id in ipairs(ids) do if id==now then show({kind="desktop",count=#ids,index=i,text=tostring(i)}) end end
    end
    function api.stop() api.timer:stop();hs.keycodes.inputSourceChanged(nil) end
    return api
end
