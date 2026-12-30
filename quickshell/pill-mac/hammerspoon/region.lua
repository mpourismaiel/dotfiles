-- Drag over part of the screen. finish gets the picture, the area and its screen.
-- With a hint the area is for something else, so no picture is taken.
return function(jobs,finish,hint)
    if jobs.selector then return end
    local screen=hs.mouse.getCurrentScreen()
    local f=screen:fullFrame()
    local canvas=hs.canvas.new(f):level(hs.canvas.windowLevels.overlay)
    canvas[1]={type="rectangle",action="fill",fillColor={white=0,alpha=.19}}
    canvas[2]={type="text",text=hint or "Drag to capture   ·   Esc to cancel",textSize=14,
        textColor={white=1},textAlignment="center",frame={x=0,y=54,w=f.w,h=30}}
    canvas[3]={type="rectangle",action="strokeAndFill",strokeWidth=2,
        strokeColor={white=1},fillColor={white=1,alpha=.16},frame={x=0,y=0,w=0,h=0}}
    local t=hs.eventtap.event.types
    local x,y,tap
    local function stop(rect)
        tap:stop()
        jobs.selector=nil
        jobs.timeout:stop()
        canvas:hide()
        jobs.snap=hs.timer.doAfter(.14,function()
            canvas:delete()
            if hint then finish(nil,rect,screen) elseif rect then finish(screen:snapshot(rect)) end
        end)
    end
    tap=hs.eventtap.new({t.leftMouseDown,t.leftMouseUp,t.leftMouseDragged,t.rightMouseDown,t.keyDown},function(e)
        local k=e:getType()
        if k==t.keyDown then
            if e:getKeyCode()~=53 then return false end
            stop()
        elseif k==t.rightMouseDown then stop()
        else
            local p=e:location()
            local a=math.min(f.w,math.max(0,p.x-f.x))
            local b=math.min(f.h,math.max(0,p.y-f.y))
            if k==t.leftMouseDown then x,y=a,b
            elseif x then
                local rect={x=math.min(a,x),y=math.min(b,y),w=math.abs(a-x),h=math.abs(b-y)}
                if k==t.leftMouseUp then stop(rect.w>2 and rect.h>2 and rect or nil)
                else canvas[3].frame=rect end
            end
        end
        return true
    end)
    jobs.timeout=hs.timer.doAfter(60,function()stop()end)
    jobs.selector=tap:start()
    canvas:show()
end
