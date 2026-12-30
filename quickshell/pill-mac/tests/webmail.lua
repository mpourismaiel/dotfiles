local workspace=dofile(debug.getinfo(1).source:sub(2):match("(.*/)").."../hammerspoon/workspace.lua")
local tabs={}
local fake={accessibilityState=function()return false end,settings={get=function()end},json=hs.json,base64=hs.base64,task={
    new=function(_,done)
        return {start=function()
            done(0,hs.base64.encode(hs.json.encode({ok=true,containers={{name='Work',id=6},{name='Other',id=2}},windows={{front=true,tabs=tabs}}})))
            return true
        end}
    end}}
local url="https://mail.example.com/owa/"
local mapping={workspace="work",container="Work"}
local api=workspace(fake,{contexts={{account="Work",name="Work"}},
    firefoxRoutes={Work=mapping},accounts={{label="Work",web={mail=url}}}}, {})
local function add(link,container)
    table.insert(tabs,{id=#tabs+1,url=link,container=container or 6,workspace="work"})
end
local function check(id)
    api.read(function()end)
    assert(#api.tabs==#tabs)
    for _,t in ipairs(api.tabs) do assert(t.mail==(t.id==id)) end
end
add("https://mail.example.com/sign-in/start")
add(url.."#authRedirect=true")
add(url.."#path=/calendar")
add(url.."auth/logon.aspx")
add(url.."#path=/mail",1)
check(nil)
add(url)
check(6)
add(url.."#path=/mail/inbox")
check(7)
local opened
assert(api.webmail("Work",function(label,target) opened=label=="Work" and target==url end) and opened)
assert(not api.webmail("Missing"))
print("PASS webmail routing")
mapping.outlookContainer="Other"
check(nil)
add(url.."#path=/mail",2)
check(8)
local routes=dofile(debug.getinfo(1).source:sub(2):match("(.*/)").."../hammerspoon/routes.lua")
for link,expected in pairs({[url]="Other",[url.."#path=/calendar"]="Other",
        ["https://mail.example.com.example.org/owa/"]="Work",["https://meet.google.com/"]="Work"}) do
    local actual
    fake.task.new=function()
        return {setInput=function(_,data) actual=hs.json.decode(data).ops[1].container end,start=function()return true end}
    end
    local open=routes(fake,{firefoxRoutes={Work=mapping},accounts={{label="Work",web={mail=url}}}}, {},function()end)
    assert(open("Work",link,true,function()end) and actual==expected)
end
print("PASS Outlook-only container override")
