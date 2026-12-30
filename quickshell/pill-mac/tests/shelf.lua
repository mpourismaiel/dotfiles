local root=debug.getinfo(1,"S").source:sub(2):match("(.*/)tests/")
local now,protected,mode,out=100,false,"text"
local pb={
 contentTypes=function() return protected and {"org.nspasteboard.ConcealedType"} or {} end,
 readURL=function() if mode=="file" then return {"file:///private/tmp/test.txt"} end end,
 readImage=function() if mode=="image" then return {size=function()return {w=20,h=25} end} end end,
 getContents=function()return "hello" end,
 writeObjects=function(obj)out=obj;return true end
}
local run=dofile(root.."hammerspoon/shelf.lua")(pb,function()return now end)
assert(run("add")[1].label=="hello")
run("copy",1);assert(out=="hello")
protected=true;assert(run("add")==nil)
protected=false;mode="image";assert(run("add")[1].label=="Image")
mode="file";assert(run("add")[1].label=="test.txt")
run("copy",1);assert(out.url=="file:///private/tmp/test.txt")
assert(#run("remove",2)==2)
now=1000;assert(#run("refresh")==0)
print("PASS shelf text, image, file, expiry and privacy")
