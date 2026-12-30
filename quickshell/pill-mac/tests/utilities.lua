local root=debug.getinfo(1,"S").source:sub(2):match("(.*/)tests/").."hammerspoon/"
local notices={}
local update=dofile(root.."developer.lua")(function(t,n,app,id,ws)
    assert(app=="Emacs" and ws=="Work");table.insert(notices,t)
end)
for _,status in ipairs({"busy","blocked","blocked","ready","running","stopped"}) do
    update({items={{ws="Work",name="buffer",status=status}}})
end
assert(table.concat(notices,",")=="Decision needed,Agent ready,Build stopped")
local app,view,reply
local env=setmetatable({hs={
    application={get=function()return app end},
    timer={doAfter=function(_,f)f() end},
    image={imageFromPath=function()return {encodeAsURLString=function()return "png" end} end},
    task={new=function(path,done,_,args)
        if path=="/usr/bin/osascript" then assert(args[2]:find("playpause"))
        else assert(path=="/usr/sbin/screencapture" and args[1]=="-ix") end
        return {start=function()done(0,"Example track");return true end}
    end}
}},{__index=_G})
local tools=assert(loadfile(root.."tools.lua","t",env))()(function(k,r)reply=r end,{},function(v)view=v end,nil,nil,function(_,cb) cb(env.hs.image.imageFromPath()) end)
tools("utility","Review");assert(view=="tools" and reply=="png")
tools("media",{player="Spotify",command=1});assert(reply.text=="Spotify is not running")
app=true;tools("media",{player="Music",command=1});assert(reply.text=="Example track")
print("PASS developer status, capture review and player dispatch with fixtures")
