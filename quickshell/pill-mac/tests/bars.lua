-- Switching themes and bars, with the real rules and the real lists from themes.js. Plain Lua.
local dir=arg[0]:match("(.*/)") or "./"
local file=assert(io.open(dir.."../../pill-ui/themes.js"));local source=file:read("a");file:close()
local bars,objectLooks={},{}
for id,bar in source:match("\nconst bars=(%b{})"):gmatch('"(%w+)":(%b{})') do bars[id]={open=bar:find('"open":',1,true) and true} end
for look,bar in source:match("\nconst objectLooks=(%b{})"):gmatch('"(%w+)":"(%w+)"') do objectLooks[look]=bar end
assert(bars.original and bars.ink.open and objectLooks.ink=="ink","themes.js could not be read")
-- The rules allow a bar with only a closed form, whether or not themes.js has one.
bars.stub={}
local rules=dofile(dir.."../hammerspoon/bars.lua")
local function start(saved) return rules(bars,objectLooks,saved or {look="orbit",open="capsules",closed="island"}) end
-- Steps are "action value". The result is the open and the closed bar.
local function check(name,want,...)
    local picked=start()
    for _,step in ipairs({...}) do
        local a,v=step:match("(%S+) (%S+)")
        assert(picked.act(a,v)==true,name..": "..step.." was refused")
    end
    local got=picked.open.." "..picked.closed
    assert(got==want,name..": "..got..", wanted "..want)
    return picked
end
for look,bar in pairs(objectLooks) do check(look.." sets both bars",bar.." "..bar,"look "..look) end
check("Classic sets both bars","original original","look classic")
check("a plain theme leaves the bars alone","capsules island","look watch")
check("leaving a theme","capsules island","look ink","look orbit")
check("theme to theme to plain","capsules island","look swordsman","look ink","look orbit")
check("Classic counts as one","capsules island","look ink","look classic","look orbit")
check("the newest bars come back","line fan","look ink","look orbit","openBar line","closedBar fan","look racer","look orbit")
check("an open bar picked by hand stays","koobideh island","look ink","openBar koobideh","look orbit")
check("a closed bar picked by hand stays","capsules racer","look ink","closedBar racer","look orbit")
check("both picked by hand stay","koobideh koobideh","look ink","layout koobideh","look orbit")
check("the same theme again sets both","ink ink","look ink","closedBar racer","look ink")
check("and leaving it still goes back","capsules island","look ink","closedBar racer","look ink","look orbit")
check("the open bar changes alone","racer island","openBar racer")
check("the closed bar changes alone","capsules racer","closedBar racer")
check("layout sets both","fan fan","layout fan")
check("dashboard is the old name of Original","original original","layout dashboard")
check("a closed-only bar can rest","capsules stub","closedBar stub")
-- What init.lua saves.
local picked=check("inside a theme","ink ink","look ink")
assert(picked.look=="ink" and picked.before=="capsules island","a theme keeps the bars before it")
picked.act("look","orbit");assert(picked.look=="orbit" and picked.before==nil,"leaving forgets them")
-- After a restart the saved bars still come back.
picked=start({look="ink",open="ink",closed="ink",before="capsules island"});picked.act("look","orbit")
assert(picked.open=="capsules" and picked.closed=="island","leaving after a restart")
picked=start({look="orbit",open="gone",closed="gone"});assert(picked.open=="capsules" and picked.closed=="capsules","unknown saved bars")
picked=start({look="orbit",open="line"});assert(picked.closed=="line","no closed bar saved")
for _,bad in ipairs({{"openBar","stub"},{"openBar","gone"},{"closedBar","gone"},{"layout","gone"},{"look",1},{"pin","ink"}}) do
    picked=start()
    assert(picked.act(bad[1],bad[2])==false and picked.open=="capsules" and picked.closed=="island" and picked.look=="orbit",bad[1].." "..bad[2].." is refused")
end
-- Back to what was saved before. What is not named, or is gone, stays.
picked=start();picked.act("look","ink");picked.put({look="orbit",before=false,open="capsules",closed="island"})
assert(picked.look=="orbit" and picked.before==nil and picked.open=="capsules" and picked.closed=="island","put")
picked.put({});picked.put({open="gone",closed="gone"});assert(picked.look=="orbit" and picked.open=="capsules" and picked.closed=="island","put nothing")
picked.put({closed="line"});assert(picked.open=="capsules" and picked.closed=="line","put one")
print("PASS theme and bar rules")
