-- The Mac and the Linux Pill place their bars with the same sums. Both are held to
-- pill-ui/geometry.json: this file checks ui.lua, tests/test_web.py the other.
local dir=arg[0]:match("(.*/)") or "./"
local json=dofile(dir.."json.lua")
local ui=dofile(dir.."../hammerspoon/ui.lua")(dir.."../../pill-ui/",json.decode,function(font) return #font end)
local n=0
for _,c in ipairs(json.decode(ui.read("geometry.json"))) do
    local g=ui.geometry({page=c.page,bar=c.bar,look=c.look,screen={w=c.screen[1],h=c.screen[2]},height=c.height,camera=c.camera,fit=c.fit})
    local d,p=g.dock or {},g.panel or {}
    for i,v in ipairs({g.width,g.height,g.shift,d.w,d.h,d.x,p.w,p.h}) do
        assert(math.abs(v-c.is[i])<.01,c.bar.." "..c.page.." "..i..": "..v.." is not "..c.is[i])
    end
    if c.room then assert(g.room.w==c.room[1] and g.room.h==c.room[2],c.bar.." leaves another room") end
    n=n+1
end
-- The whole page, as the web view gets it.
local page=ui.page('cat"','{"platform":"</script>"}')
assert(page:find('data-theme="cat"',1,true) and page:find('const HOST={"platform":"\\u003c/script>"};',1,true),"the page starts wrong")
assert(select(2,page:gsub("</script>",""))==1,"a script ends too early")
assert(page:find("function conferenceLink",1,true) and not page:find("ObjC.import",1,true),"accounts.js is cut wrong")
assert(not page:find("@[%w%-]+%.woff2"),"a font is missing")
print("PASS · "..n.." bar positions, and the page is whole")
