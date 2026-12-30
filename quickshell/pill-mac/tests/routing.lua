-- Clone only the routing function so no live inbox or desktop state is changed.
local function up(fn,name)
    for n=1,80 do
        local key,value=debug.getupvalue(fn,n)
        if key==name then return value end
    end
    error(name)
end
local route=up(pill.notify,"visibleAlerts")
local copy=assert(load(string.dump(route)))
local mock={account="Personal"}
local values={_ENV=_G,private=false,activeContext=mock,routes=up(route,"routes"),
    alerts={{app="Mattermost"},{app="Microsoft Teams"},{app="Teams"},{app="Slack"},{app="Pill"}}}
for i=1,20 do
    local k=debug.getupvalue(copy,i)
    if not k then break end
    assert(values[k]~=nil,k)
    debug.setupvalue(copy,i,values[k])
end
-- Expect what local.lua and the inbox routes say, plus the Pill's own alert.
local accounts={}
for _,account in pairs(values.routes) do accounts[account]=true end
for account in pairs(accounts) do
    mock.account=account
    local expected=1
    for _,item in ipairs(values.alerts) do if values.routes[item.app]==account then expected=expected+1 end end
    local rows=copy()
    assert(#rows==expected and rows[#rows].app=="Pill")
    for i=1,#rows-1 do assert(rows[i].account==account) end
end
print("PASS installed Slack, Mattermost and Teams routing with synthetic alerts")
