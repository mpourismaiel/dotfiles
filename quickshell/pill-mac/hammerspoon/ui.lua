-- The pages, styles, fonts and sizes that the Mac Pill shares with the Linux one.
-- They live in quickshell/pill-ui, next to pill-mac. decode reads JSON and base64
-- encodes a font. It uses nothing from Hammerspoon, so tests/geometry.lua can load it.
return function(dir,decode,encode)
    local M={}
    function M.read(file)
        local f=assert(io.open(dir..file,"rb"))
        local body=f:read("*a")
        f:close()
        return body
    end
    -- Inline the bundled fonts so no page needs the network or a file URL.
    function M.styles(...)
        local css={}
        for _,name in ipairs({...}) do css[#css+1]=M.read(name..".css") end
        return (table.concat(css,"\n"):gsub("@([%w%-]+%.woff2)",function(font)
            return "data:font/woff2;base64,"..encode(M.read("fonts/"..font))
        end))
    end
    local ui=decode(M.read("ui.json"))
    local themes=M.read("themes.js")
    M.sizes,M.camera,M.hover=ui.sizes,ui.camera,ui.hover
    M.bars=decode(themes:match("\nconst bars=(%b{})"))
    M.objectLooks=decode(themes:match("\nconst objectLooks=(%b{})"))
    -- The name of every theme, and the tiles of Tools: {name, action, value}.
    M.lookNames={}
    for id,name in themes:match("\nconst looks = (%b{})"):gmatch('\n  (%w+):%["([^"]+)"') do M.lookNames[id]=name end
    M.tiles=decode(M.read("dock.js"):match("const toolTiles=HOST%.tiles||(%b[])"))
    -- Themes with scenery get a clear strip under each page.
    M.worlds,M.stage={},tonumber(themes:match("const stageHeight=(%d+)"))
    for id in themes:match("const worldLooks=%[(.-)%]"):gmatch('"(%w+)"') do M.worlds[id]=true end
    -- The whole page. host is JSON that tells the scripts where they run (host.js).
    function M.page(look,host)
        local scripts={}
        for _,name in ipairs(ui.scripts) do
            local body,part=M.read(name..".js"),ui.part[name]
            if part then
                local from=assert(body:find(part[1],1,true))
                body=body:sub(from,assert(body:find(part[2],from,true))-1)
            end
            scripts[#scripts+1]=body
        end
        return '<!doctype html><html lang="en" data-theme="'..look:gsub("%W","")..'"><meta charset="utf-8"><title>Pill</title><style>'..M.styles(table.unpack(ui.styles))..
            '</style><main></main><script>const HOST='..host:gsub("<","\\u003c")..";\n"..table.concat(scripts,"\n")..'\nsend("ready");send("weather",zoneName());</script>'
    end
    -- Where the bar and the page go. o: page, bar (its id), look, screen {w,h}, height
    -- of the menu bar and camera, the width to keep clear in the middle (0 for none).
    -- fit is the size the page asked for itself, and room in the answer the most it may have.
    -- shift moves the window sideways, for a bar that is not in the middle.
    -- pill/webui.py does the same sums, and pill-ui/geometry.json holds both to them.
    function M.geometry(o)
        local name,shape,camera,bar=o.page,M.bars[o.bar],o.camera,o.height
        local size={M.sizes[name][1],M.sizes[name][2]}
        if name~="idle" and name~="home" and M.worlds[o.look] then size[2]=size[2]+M.stage end
        if name=="home" and o.look=="classic" then size={760,248} end
        local most,fit=math.min(o.screen.w,size[1]+68)-68,o.fit
        local room={w=most,h=math.min(o.screen.h,size[2])}
        if o.bar=="original" and fit then size={math.min(room.w,fit.w),math.min(room.h,fit.h)} end
        local g={room=room,mode=o.bar=="original" and "dashboard" or "capsules",shift=0,
            width=math.min(o.screen.w,(name=="idle" and camera+176 or size[1])+(name=="idle" and 24 or 68)),
            height=name=="idle" and bar or math.min(o.screen.h,size[2])}
        if g.mode=="dashboard" then return g end
        local labels=o.screen.w>=1180
        room.w=math.min(o.screen.w,size[1])
        local panel={w=fit and math.min(room.w,fit.w) or room.w}
        local kind=name=="idle" and "closed" or name=="home" and "open" or "page"
        -- Without a camera some bars need another form, and none is beside anything.
        local form=camera==0 and shape.bare and shape.bare[kind] or shape[kind]
        local right=shape.right and camera>0
        local reach=not labels and name~="idle" and shape.short or form[1]
        if shape.scale and name=="idle" then reach=reach*bar/37 end
        local w=reach=="screen" and o.screen.w or reach=="panel" and panel.w or math.min(o.screen.w,camera+reach*(shape.right and 1 or 2))
        local h=form[2]==0 and bar or form[2]<0 and bar-form[2] or form[2]<bar and form[2]>30 and bar+2 or form[2]
        local dock={h=h,camera=camera,labels=labels,w=w,left=right and -camera/2 or -w/2,gap=shape.gap or 0}
        room.h=math.min(o.screen.h-h-12,size[2])
        panel.h=fit and math.min(room.h,fit.h) or room.h
        if name=="idle" or name=="home" then
            g.width,g.height=w,h
            g.shift=dock.left+w/2
        else g.width,g.height=math.min(o.screen.w,math.max(right and 2*(w-camera/2) or w,panel.w)),h+dock.gap+panel.h end
        dock.x=g.width/2-g.shift+dock.left
        g.dock,g.panel=dock,panel
        return g
    end
    return M
end
