-- Only query hardware when a matching dashboard control is requested.
return function(hs, emit, jobs)
    local wifiAPI = hs.wifi
    local blue = "/opt/homebrew/bin/blueutil"
    if not hs.fs.attributes(blue) then blue="/usr/local/bin/blueutil" end
    local function send(kind, info)
        info.kind=kind
        emit("quickStatus",info)
    end
    local function wifi()
        local d=wifiAPI.interfaceDetails() or {}
        local name=wifiAPI.currentNetwork()
        if name=="" or name=="<redacted>" then name=nil end
        local linked=name or d.bssid or ((d.transmitRate or 0)>0 and (d.rssi or 0)<0)
        local text=not d.power and "Off" or not linked and "Not connected" or name or "Connected"
        send("wifi",{text=text,private=d.power and linked and not name or false})
    end
    local location, stopLocation
    local function requestName()
        local status=hs.location.authorizationStatus()
        if status=="restricted" or status=="denied" then
            hs.alert.show("Allow Hammerspoon in Privacy & Security → Location Services")
            return
        end
        if not location then location=hs.location.new() end
        location:startTracking()
        if stopLocation then stopLocation:stop() end
        stopLocation=hs.timer.doAfter(5,function() location:stopTracking(); wifi() end)
    end
    local pending=false
    local function bluetooth(power)
        if pending then return end
        local toggle=power=="on" or power=="off"
        local path=toggle and blue or "/usr/sbin/system_profiler"
        local args=toggle and {"--power",power} or {"SPBluetoothDataType","-json"}
        local task,timeout
        local function finish(code,out)
            if not jobs[task] then return end
            jobs[task]=nil
            pending=false
            if timeout then timeout:stop() end
            if toggle then
                if code~=0 then hs.alert.show("Bluetooth change failed. Check Bluetooth permissions.") end
                bluetooth()
                return
            end
            local report=code==0 and hs.json.decode(out) or {}
            local bt=((report or {}).SPBluetoothDataType or {})[1] or {}
            local state=(bt.controller_properties or {}).controller_state
            local connected=bt.device_connected or {}
            local count=#connected
            local label=state=="attrib_off" and "Off" or state=="attrib_on" and "On" or "Unavailable"
            if count==1 then label=next(connected[1]) or label
            elseif count>1 then label=count.." connected" end
            send("bluetooth",{text=label,on=state=="attrib_on",canToggle=state~=nil and hs.fs.attributes(blue)~=nil})
        end
        task=hs.task.new(path,finish,args)
        if not task then send("bluetooth",{text="Unavailable"}); return end
        jobs[task]=true
        pending=true
        timeout=hs.timer.doAfter(10,function()
            if jobs[task] then task:terminate(); finish(1,"") end
        end)
        if not task:start() then finish(1,"") end
    end
    return function(kind,value)
        if kind=="wifi" then
            if value=="request" then requestName() else wifi() end
        elseif kind=="bluetooth" then bluetooth(value)
        elseif kind=="sound" then
            local device=hs.audiodevice.defaultOutputDevice()
            if device and device:volume() then
                if type(value)=="number" then
                    device:setVolume(math.min(100,math.max(0,value)))
                elseif value=="mute" then device:setMuted(not device:muted()) end
                send(kind,{level=device:volume(),muted=device:muted()})
            else send(kind,{text="Fixed output"}) end
        end
    end
end
