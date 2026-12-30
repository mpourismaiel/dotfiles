-- Installed apps for the Launcher. Paths outside this list are never opened.
return function(hs,emit)
    local home=os.getenv("HOME")
    local folders={"/Applications",home.."/Applications","/System/Applications","/System/Applications/Utilities","/Applications/Utilities"}
    local known,rows,scanned={},{},0
    local api={}
    local function scan()
        known,rows={},{}
        local function add(folder,deep)
            if not hs.fs.attributes(folder) then return end
            for file in hs.fs.dir(folder) do
                local path=folder.."/"..file
                local name=file:match("^(.+)%.app$")
                if name then
                    if not known[path] then known[path]=true;rows[#rows+1]={name=name,path=path} end
                elseif deep and file:sub(1,1)~="." and hs.fs.attributes(path,"mode")=="directory" then add(path,false) end
            end
        end
        for _,folder in ipairs(folders) do add(folder,folder:match("/Applications$") and not folder:match("^/System")) end
        scanned=os.time()
    end
    function api.open()
        if os.time()-scanned>300 then scan() end
        emit("launcherApps",rows)
    end
    function api.icons(paths)
        local art={}
        for i,path in ipairs(paths) do
            if i>24 then break end
            local image=known[path] and hs.image.iconForFile(path)
            if image then art[path]=image:setSize({w=64,h=64}):encodeAsURLString() end
        end
        emit("launcherArt",art)
    end
    function api.launch(path)
        if not known[path] then return false end
        return hs.application.open(path)~=nil
    end
    return api
end
