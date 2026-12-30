-- The Wi-Fi and Bluetooth lists with pretend networks, devices and commands. Plain Lua.
local dir=arg[0]:match("(.*/)") or "./"
local sent,calls,replies,timers={},{},{},{}
local current="Home"
local scanResult={
    {ssid="Home",rssi=-70,security={"WPA2 Personal"}},{ssid="Home",rssi=-50,security={"WPA2 Personal"}},
    {ssid="Office",rssi=-60,security={"WPA2 Enterprise"}},{ssid="Cafe",rssi=-80,security={"None"}},
    {ssid="Next door",rssi=-55,security={"WPA2 Personal"}},{rssi=-40}}
local report={SPBluetoothDataType={{controller_properties={controller_state="attrib_on"},
    device_connected={{Buds={device_address="AA:BB:CC:DD:EE:01",device_batteryLevelLeft="80%"}}},
    device_not_connected={{Mouse={device_address="AA:BB:CC:DD:EE:02"}}}}}}
local near={{name="Speaker",address="aa-bb-cc-dd-ee-03"},{name="Mouse",address="aa-bb-cc-dd-ee-02",paired=true}}
local function timer(_,fn) local t={fn=fn,stop=function(self) self.off=true end};timers[#timers+1]=t;return t end
local hs={
    fs={attributes=function() return true end},
    json={decode=function(t) if t=="report" then return report elseif t=="near" then return near end error("not json") end},
    timer={doAfter=timer,doEvery=timer},
    wifi={interfaces=function() return {"en0"} end,interfaceDetails=function() return {power=true} end,currentNetwork=function() return current end,
        backgroundScan=function(cb) cb(scanResult) end,setPower=function() end,disassociate=function() current=nil end},
    task={new=function(path,cb,args)
        local line=path:match("[^/]+$").." "..table.concat(args," ")
        return {start=function()
            calls[#calls+1]=line
            for k,r in pairs(replies) do if line:find(k,1,true) then cb(r[1],r[2],r[3] or "") return true end end
            cb(0,"","") return true
        end,terminate=function() end}
    end}}
replies["-listpreferred"]={0,"Preferred networks on en0:\n\tHome\n\tOffice\n"}
replies["SPBluetooth"]={0,"report"}
local connect=dofile(dir.."../hammerspoon/connect.lua")(hs,function(_,v) sent[v.kind]=v.state end,{})
local function names(rows) local o={} for i,r in ipairs(rows) do o[i]=r.name end return table.concat(o,",") end
local function last() return calls[#calls] end

connect({["do"]="wifi"})
local w=sent.wifi
assert(names(w.rows)=="Home,Office,Next door,Cafe","joined, then saved, then strongest: "..names(w.rows))
assert(w.rows[1].on and w.rows[1].bars==3,"the strongest signal of a name counts")
assert(w.rows[2].work and w.rows[2].known and not w.rows[3].known and w.rows[3].lock and not w.rows[4].lock)
-- A saved network needs no password. A wrong one says so and asks.
replies["Next door"]={0,"Failed to join network Next door.\n"}
connect({["do"]="join",name="Next door",password="nope"})
assert(sent.wifi.failed=="Next door" and sent.wifi.ask=="Next door" and sent.wifi.error:match("Wrong password") and not sent.wifi.busy)
replies["Cafe"]={0,"Could not find network Cafe.\n"}
connect({["do"]="join",name="Cafe"})
assert(sent.wifi.error=="Not in range now" and not sent.wifi.ask and last()=="networksetup -setairportnetwork en0 Cafe")
connect({["do"]="join",name="Office"})
assert(sent.wifi.busy=="Office","waits until the Mac says it is on that network")
current="Office";timers[#timers].fn()
assert(not sent.wifi.busy and not sent.wifi.failed and sent.wifi.rows[2].on and not sent.wifi.rows[1].on)
scanResult={{rssi=-40}};current=nil
connect({["do"]="wifi"});assert(sent.wifi.hidden,"no names means macOS hides them")

connect({["do"]="bluetooth"})
local b=sent.bluetooth
assert(names(b.rows)=="Buds,Mouse" and b.rows[1].on and b.rows[1].battery=="Left 80%" and b.power)
local before=#calls
connect({["do"]="connect",id="--power"});assert(#calls==before,"only an address is passed on")
replies["--connect"]={1,"","Failed to connect"}
connect({["do"]="connect",id="AA:BB:CC:DD:EE:02"})
assert(sent.bluetooth.failed=="AA:BB:CC:DD:EE:02" and sent.bluetooth.error:match("No answer"))
replies["--inquiry"]={0,"near"}
connect({["do"]="nearby"});assert(names(sent.bluetooth.near)=="Speaker","paired devices are not new")
connect({["do"]="pair",id="aa-bb-cc-dd-ee-03"});assert(#sent.bluetooth.near==0 and not sent.bluetooth.error)
replies["--disconnect"]={134,"","it may be due to absence of access to Bluetooth API"}
connect({["do"]="disconnect",id="AA:BB:CC:DD:EE:01"});assert(sent.bluetooth.error=="permission")
print("PASS connections: Wi-Fi order, passwords, range, Bluetooth, permission")
