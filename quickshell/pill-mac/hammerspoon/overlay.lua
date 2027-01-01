-- One surface under the Pill for the change strip and up to three alerts.
-- told hears "shown" once a card that stays is drawn, "shut" when its × is clicked and
-- "no" when its second button is.
return function(hs,html,opened,told)
    local api={}
    local wide=400
    local port=hs.webview.usercontent.new("overlay")
    local view=hs.webview.new({x=0,y=0,w=wide,h=1},{},port)
    view:windowStyle({"borderless","nonactivating"}):transparent(true):shadow(false):allowTextEntry(false)
        :allowNewWindows(false):level(hs.drawing.windowLevels.overlay)
        :behaviorAsLabels({"canJoinAllSpaces","fullScreenAuxiliary","stationary","ignoresCycle"})
    local ready,height,top,look=false,0,32,nil
    api.view=view
    local function call(fn,data)
        if ready then view:evaluateJavaScript(fn.."("..hs.json.encode({data}).."[0])") end
    end
    local function frame()
        local screen=hs.screen.mainScreen()
        local f=screen:fullFrame()
        local y=math.max(43,screen:frame().y-f.y+9)
        if screen:id()==hs.screen.primaryScreen():id() then y=math.max(y,top+9) end
        return {x=math.floor(f.x+(f.w-wide)/2),y=f.y+math.min(y,f.h-height),w=wide,h=math.max(1,height)}
    end
    function api.place(below)
        top=below or top
        if height>0 then view:frame(frame()) end
    end
    function api.alert(item) call("addAlert",item) end
    function api.drop(key) call("dropAlert",key) end
    function api.change(item) call("addChange",item) end
    function api.look(value) look=value;call("setLook",value) end
    function api.close() height=0;view:hide();call("clearAll",true) end
    function api.visible() return height>0 end
    function api.contains(p)
        if height==0 then return false end
        local f=view:frame()
        return p.x>=f.x and p.x<f.x+f.w and p.y>=f.y and p.y<f.y+f.h
    end
    port:setCallback(function(msg)
        local m=msg.body or msg
        if m.action=="ready" then ready=true;if look then call("setLook",look) end
        elseif m.action=="height" then
            height=tonumber(m.value) or 0
            if height>0 then view:frame(frame());view:show() else view:hide() end
        elseif m.action=="open" or m.action=="act" then opened(m.value,m.action=="act")
        elseif m.action=="done" and type(m.value)=="table" then opened(m.value.id,false,tonumber(m.value.index))
        elseif (m.action=="shown" or m.action=="shut" or m.action=="no") and told then told(m.action,m.value) end
    end)
    view:html(html)
    return api
end
