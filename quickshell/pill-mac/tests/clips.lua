-- Clipboard history on disk, on a pasteboard and in a folder of its own.
local dir=debug.getinfo(1,"S").source:sub(2):match("(.*/)tests/")
local pb=hs.pasteboard.uniquePasteboard()
local folder=os.tmpname();os.remove(folder)
local board=setmetatable({
    contentTypes=function() return hs.pasteboard.contentTypes(pb) end,getContents=function() return hs.pasteboard.getContents(pb) end,
    readImage=function() return hs.pasteboard.readImage(pb) end,readURL=function(_,all) return hs.pasteboard.readURL(pb,all) end,
    readDataForUTI=function(_,t) return hs.pasteboard.readDataForUTI(pb,t) end,writeObjects=function(v) return hs.pasteboard.writeObjects(v,pb) end,
    writeAllData=function(_,v) return hs.pasteboard.writeAllData(pb,v) end,setContents=function(v) return hs.pasteboard.setContents(v,pb) end},{__index=hs.pasteboard})
local mock=setmetatable({pasteboard=board},{__index=hs})
local front="com.example.editor"
local app={bundleID=function() return front end,name=function() return "Editor" end}
local function open() return dofile(dir.."hammerspoon/clips.lua")(mock,{dir=folder,limit=3,front=function() return app end}) end
local ok,err=pcall(function()
    local c=open()
    local function copy(text) hs.pasteboard.setContents(text,pb);return c.capture() end
    copy("one");copy("two");copy("one")
    assert(#c.rows().rows==2 and c.rows().rows[1].text=="one" and c.rows().rows[1].count==2,"the same text twice")
    assert(hs.execute("/usr/bin/stat -f %Lp '"..folder.."'"):match("700"),"folder is private")
    c.pin(c.rows().rows[2].id)
    for _,t in ipairs({"a","b","c","d"}) do copy(t) end
    local rows=c.rows().rows
    assert(#rows==4 and rows[1].text=="two" and rows[1].pin and rows[2].text=="d","limit counts what is not pinned")
    hs.pasteboard.writeObjects(hs.image.imageFromAppBundle("com.apple.finder"),pb);c.capture()
    -- A new start reads the same history back.
    c=open();rows=c.rows().rows
    assert(#rows==4 and rows[1].pin=="b" and rows[2].image and rows[3].text=="d" and rows[3].app=="Editor","history survives")
    hs.pasteboard.setContents("x",pb);assert(c.use(rows[2].id) and hs.pasteboard.readImage(pb),"image from disk")
    hs.pasteboard.writeAllData(pb,{["public.utf8-plain-text"]="secret",["org.nspasteboard.ConcealedType"]=""});assert(not c.capture(),"marked secrets")
    front="com.apple.Passwords";assert(not copy("password"),"password apps");front="x"
    c.clear();assert(#c.rows().rows==1);c.clear(true)
    assert(hs.execute("/bin/ls '"..folder.."'")=="","nothing is left behind")
end)
hs.execute("/bin/rm -rf '"..folder.."'")
hs.pasteboard.deletePasteboard(pb)
assert(ok,err)
print("PASS clipboard history")
