local pid,focused=10,8
local app={bundleID=function()return "sample" end,pid=function()return pid end}
local function window(id)
 return {application=function()return app end,id=function()return id end,isStandard=function()return true end,
 title=function()return "Example" end,isMinimized=function()return false end,focus=function()focused=id;return true end}
end
local live={window(7),window(8)}
local mock={accessibilityState=function()return true end,screen={primaryScreen=function()end},
 spaces={spacesForScreen=function()return {121,122}end,windowSpaces=function()return {122}end},
 window={focusedWindow=function()return window(focused)end,filter={default={getWindows=function()return live end}}}}
local dir=debug.getinfo(1,"S").source:sub(2):match("(.*/)tests/")
local scan,activate=dofile(dir.."hammerspoon/windows.lua")(mock,{"sample"})
local rows=scan()
assert(#rows==2 and rows[1].desktop=="Desktop 2")
assert(rows[2].active and not rows[1].active)
assert(activate(8) and focused==8)
live={window(7)}
assert(not activate(8))
pid=99
assert(not activate(7))
print("PASS · window groups, desktop labels and stale targets")
