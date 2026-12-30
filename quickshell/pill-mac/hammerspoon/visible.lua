-- After a deep sleep WebKit can lose a window's picture for good: the page still answers,
-- the window counts as visible, and nothing is drawn. Only a new window helps.
-- watch(id, idle, restart): id() is the window, idle() is true when it must not be judged.
return function(hs)
    local M={}
    -- true: nothing drawn. nil: could not tell.
    function M.blank(id)
        local image=id and hs.window.snapshotForID(id,true)
        local size=image and image:size()
        if not size or size.w<2 or size.h<2 then return nil end
        for row=1,3 do
            for column=1,40 do
                local color=image:colorAt({x=size.w*column/41,y=size.h*row/4})
                if color and (color.alpha or 1)>.1 then return false end
            end
        end
        return true
    end
    function M.watch(id,idle,restart)
        local again
        return function()
            if again or idle() or not M.blank(id()) then return end
            -- Look twice: a page may be between two drawings.
            again=hs.timer.doAfter(3,function()
                again=nil
                if idle() or not M.blank(id()) then return end
                -- If a new window did not help, do not restart in circles.
                local last=tonumber(hs.settings.get("pill.blankRestart")) or 0
                if os.time()-last<600 then return end
                hs.settings.set("pill.blankRestart",os.time())
                restart()
            end)
        end
    end
    return M
end
