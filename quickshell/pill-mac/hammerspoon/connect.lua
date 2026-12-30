-- The Wi-Fi and Bluetooth lists in the Tray. Nothing is read until a list is opened.
return function(hs,emit,jobs)
    local blue="/opt/homebrew/bin/blueutil"
    if not hs.fs.attributes(blue) then blue="/usr/local/bin/blueutil" end
    local wifi,bt={},{}
    local function send(kind) emit("netUpdate",{kind=kind,state=kind=="wifi" and wifi or bt}) end
    -- One command with a time limit. finish(code,text) runs once.
    local function run(path,args,limit,finish)
        local task,timer
        local function done(code,out,err)
            if not jobs[task] then return end
            jobs[task]=nil
            timer:stop()
            finish(code,(out or "")..(err or ""),out or "")
        end
        task=hs.task.new(path,done,args)
        if not task then return finish(1,"","") end
        jobs[task]=true
        timer=hs.timer.doAfter(limit,function() if jobs[task] then task:terminate();done(1,"","timed out") end end)
        if not task:start() then done(1,"","") end
    end

    local known={}
    local function port() return (hs.wifi.interfaces() or {})[1] or "en0" end
    local function rows(found)
        local now=hs.wifi.currentNetwork()
        local best,list={},{}
        for _,n in ipairs(type(found)=="table" and found or {}) do
            local name=n.ssid
            if name and name~="" and (not best[name] or n.rssi>best[name].rssi) then
                local kinds=table.concat(type(n.security)=="table" and n.security or {tostring(n.security)}," ")
                best[name]={name=name,rssi=n.rssi,on=name==now,known=known[name]==true,
                    lock=not kinds:match("^None") and kinds~="Open",work=kinds:match("Enterprise")~=nil}
            end
        end
        if now and not best[now] then best[now]={name=now,rssi=-50,on=true,known=true,lock=true} end
        for _,row in pairs(best) do
            row.bars=row.rssi>=-60 and 3 or row.rssi>=-75 and 2 or 1
            list[#list+1]=row
        end
        table.sort(list,function(a,b)
            if a.on~=b.on then return a.on end
            if a.known~=b.known then return a.known end
            if a.rssi~=b.rssi then return a.rssi>b.rssi end
            return a.name<b.name
        end)
        return list
    end
    local function scan()
        wifi.power=(hs.wifi.interfaceDetails() or {}).power==true
        if not wifi.power then wifi.rows,wifi.scanning={},false return send("wifi") end
        if wifi.scanning then return send("wifi") end
        wifi.scanning=true
        -- A scan takes about ten seconds. Start with the network in use.
        wifi.rows=wifi.rows and #wifi.rows>0 and wifi.rows or rows()
        send("wifi")
        run("/usr/sbin/networksetup",{"-listpreferredwirelessnetworks",port()},10,function(_,_,out)
            known={}
            for line in out:gmatch("[^\n]+") do
                local name=line:match("^%s+(.-)%s*$")
                if name then known[name]=true end
            end
            local ended
            local function finish(found)
                if ended then return end
                ended=true
                jobs.scanLimit:stop()
                wifi.scanning=false
                if type(found)=="table" then wifi.rows=rows(found) elseif not wifi.rows then wifi.rows=rows() end
                -- Without Location access macOS hides every name.
                wifi.hidden=type(found)=="table" and #found>0 and #wifi.rows==0
                send("wifi")
            end
            jobs.scanLimit=hs.timer.doAfter(20,finish)
            jobs.scan=hs.wifi.backgroundScan(finish)
        end)
    end
    local function settle(name)
        local tries=0
        if jobs.join then jobs.join:stop() end
        jobs.join=hs.timer.doEvery(1,function()
            tries=tries+1
            local now=hs.wifi.currentNetwork()
            if now==name or tries>=12 then
                jobs.join:stop();jobs.join=nil
                wifi.busy=nil
                if now~=name then wifi.failed,wifi.error=name,"Did not connect" end
                for _,row in ipairs(wifi.rows or {}) do row.on=row.name==now;row.known=row.known or row.on end
                send("wifi")
            end
        end)
    end
    local function join(name,password)
        if wifi.busy or type(name)~="string" or name=="" then return end
        wifi.busy,wifi.error,wifi.failed=name,nil,nil
        send("wifi")
        local args={"-setairportnetwork",port(),name}
        if type(password)=="string" and password~="" then args[4]=password end
        run("/usr/sbin/networksetup",args,30,function(code,text)
            -- networksetup exits with 0 and prints a line when it fails.
            if code~=0 or text:find("%S") then
                wifi.busy,wifi.failed=nil,name
                wifi.error=text:match("Could not find") and "Not in range now" or args[4] and "Wrong password, or no answer" or "Needs its password"
                wifi.ask=not text:match("Could not find") and name or nil
                return send("wifi")
            end
            wifi.ask=nil
            settle(name)
        end)
    end

    local function devices(after)
        run("/usr/sbin/system_profiler",{"SPBluetoothDataType","-json"},15,function(code,_,out)
            local ok,report=pcall(hs.json.decode,out)
            local info=code==0 and ok and ((report or {}).SPBluetoothDataType or {})[1] or {}
            local list,seen={},{}
            for _,group in ipairs({"device_connected","device_not_connected"}) do
                for _,item in ipairs(info[group] or {}) do for name,d in pairs(item) do
                    local levels={}
                    for _,k in ipairs({"Main","Left","Right","Case"}) do
                        local v=d["device_batteryLevel"..k]
                        if v then levels[#levels+1]=(k=="Main" and "" or k.." ")..v end
                    end
                    seen[(d.device_address or ""):lower():gsub("-",":")]=true
                    list[#list+1]={name=name,id=d.device_address,on=group=="device_connected",type=d.device_minorType,
                        battery=#levels>0 and table.concat(levels," · ") or nil}
                end end
            end
            table.sort(list,function(a,b) if a.on~=b.on then return a.on end return a.name:lower()<b.name:lower() end)
            bt.power=(info.controller_properties or {}).controller_state=="attrib_on"
            bt.rows=list
            bt.can=hs.fs.attributes(blue)~=nil
            if after then after() end
            send("bluetooth")
        end)
    end
    local function deny(text) return text:match("absence of access") and "permission" end
    local function act(verb,id,limit)
        if bt.busy or type(id)~="string" or not id:match("^%x%x[:-]%x%x[:-]%x%x[:-]%x%x[:-]%x%x[:-]%x%x$") then return end
        bt.busy,bt.error,bt.failed=id,nil,nil
        send("bluetooth")
        run(blue,{"--"..verb,id},limit,function(code,text)
            bt.busy=nil
            if code~=0 then
                bt.failed=id
                bt.error=deny(text) or verb=="pair" and "Could not pair. Is it in pairing mode?" or "No answer. Is it on and near?"
            elseif verb=="pair" then
                for i,row in ipairs(bt.near or {}) do if row.id==id then table.remove(bt.near,i) break end end
            end
            devices()
        end)
    end
    local function nearby()
        if bt.scanning then return end
        bt.scanning,bt.error,bt.failed=true,nil,nil
        send("bluetooth")
        run(blue,{"--inquiry","8","--format","json"},40,function(code,text,out)
            bt.scanning=false
            local ok,found=pcall(hs.json.decode,out)
            if code~=0 or not ok then bt.error=deny(text) or "Search failed"
            else
                bt.near={}
                for _,d in ipairs(found or {}) do
                    if not d.paired then bt.near[#bt.near+1]={name=d.name or d.address,id=d.address} end
                end
            end
            send("bluetooth")
        end)
    end
    return function(v)
        if type(v)~="table" then return end
        local what=v["do"]
        if what=="wifi" then wifi.error,wifi.failed,wifi.ask=nil,nil,nil;scan()
        elseif what=="wifiPower" then
            hs.wifi.setPower(v.on==true)
            jobs.wifiPower=hs.timer.doAfter(v.on and 3 or 1,scan)
        elseif what=="join" then join(v.name,v.password)
        elseif what=="leave" then
            hs.wifi.disassociate()
            jobs.wifiPower=hs.timer.doAfter(1.5,scan)
        elseif what=="bluetooth" then bt.error,bt.failed=nil,nil;devices()
        elseif what=="bluetoothPower" then
            run(blue,{"--power",v.on and "on" or "off"},10,function(code,text)
                bt.error=code~=0 and (deny(text) or "Bluetooth did not change") or nil
                jobs.bluetoothPower=hs.timer.doAfter(1,function() devices() end)
            end)
        elseif what=="connect" or what=="disconnect" then act(what,v.id,30)
        elseif what=="pair" then act("pair",v.id,45)
        elseif what=="nearby" then nearby() end
    end
end
