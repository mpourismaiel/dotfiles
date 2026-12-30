-- The part of an object bar that hangs under the notch. It is a canvas because
-- a canvas lets clicks through, and the area below the menu bar belongs to the app.
return function(hs)
    local api={}
    local canvas,timer,clock,art,frame,visible
    local function stop() if timer then timer:stop();timer=nil end end
    local function image(data) return data and data~="" and hs.image.imageFromURL(data) or nil end
    -- A short swing or a blink. Nothing runs between them.
    function api.move(size)
        if not visible or not art or art.calm or timer then return end
        if art.blink then
            canvas[1].image=art.blink
            timer=hs.timer.doAfter(.13,function() timer=nil;if canvas and art then canvas[1].image=art.still end end)
        elseif art.moving then
            local start=hs.timer.secondsSinceEpoch()
            local x=art.w/2
            timer=hs.timer.doEvery(1/30,function()
                local t=hs.timer.secondsSinceEpoch()-start
                local angle=t<2.4 and (size or 5)*math.exp(-1.5*t)*math.sin(t*6.5) or 0
                canvas[2].transformation=hs.canvas.matrix.translate(x,0):rotate(angle):translate(-x,0)
                if t>=2.4 then stop() end
            end)
        end
    end
    local function draw()
        stop()
        if not (visible and art and frame) then if canvas then canvas:hide() end;return end
        local f={x=frame.center-art.w/2,y=frame.y,w=art.w,h=art.h}
        if not canvas then
            canvas=hs.canvas.new(f):level(hs.canvas.windowLevels.status)
                :behaviorAsLabels({"canJoinAllSpaces","fullScreenAuxiliary","stationary","ignoresCycle"})
        end
        canvas:frame(f)
        local all={x=0,y=0,w=art.w,h=art.h}
        canvas[1]={type="image",image=art.still,frame=all,imageScaling="scaleToFit"}
        if art.moving then canvas[2]={type="image",image=art.moving,frame=all,imageScaling="scaleToFit"}
        elseif canvas[2] then canvas[2]=nil end
        canvas:show()
    end
    function api.set(v)
        art={id=v.id,w=v.w,h=v.h,still=image(v.still),moving=image(v.moving),blink=image(v.blink),calm=v.calm}
        if not art.still then art=nil end
        draw()
        if v.landed then api.move(13) end
    end
    -- id is the closed bar at rest, or nil while a page or another bar is open.
    function api.place(id,center,y)
        frame={center=center,y=y}
        visible=id~=nil and art~=nil and art.id==id
        api.wanted=id
        draw()
    end
    function api.receive(v)
        if v.id~=api.wanted then return end
        visible=true
        api.set(v)
    end
    clock=hs.timer.doEvery(11,function() api.move(5) end)
    function api.state() return {visible=visible and canvas~=nil and canvas:isShowing() or false,id=art and art.id,frame=canvas and canvas:frame(),moving=timer~=nil,clock=clock:running()} end
    return api
end
