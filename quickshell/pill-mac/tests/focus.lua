local dir=debug.getinfo(1,"S").source:sub(2):match("(.*/)tests/")
local saved
local fake={settings={get=function()return saved end,set=function(_,v)saved=v end,clear=function()saved=nil end}}
local mode=dofile(dir.."hammerspoon/focus.lua")(fake)
local team={app="Teams"}
assert(mode.allowed(team,"Work","Personal"))
mode.set{kind="quiet",minutes=25}
assert(saved.ends>=os.time()+1499 and not mode.allowed(team))
saved.ends=os.time()-1
assert(mode.allowed(team))
mode.set{kind="workspace",minutes=50}
assert(mode.allowed(team,"Work","Work") and not mode.allowed(team,"Work","Personal"))
mode.set{kind="meetings",minutes=0}
assert(not saved.ends and mode.allowed({app="Pill",kind="meeting",title="Sync"}) and not mode.allowed(team))
mode.set{kind="off"}
assert(mode.allowed(team))
print("PASS Focus duration, expiry, workspace, meeting and off")
