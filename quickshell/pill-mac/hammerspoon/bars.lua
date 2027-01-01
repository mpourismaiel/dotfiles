-- Which theme and bars are picked, and how one tap changes them. It uses nothing from
-- Hammerspoon, so tests/bars.lua can load it. bars and objectLooks come from themes.js.
-- saved is the last pick: look, open, closed, and before, the bars to return to.
return function(bars,objectLooks,saved)
    local M={look=saved.look,before=saved.before}
    -- Some themes are one object, or the dashboard, and bring their own bar.
    local function themeBar(look) if look=="classic" then return "original" end return objectLooks[look] end
    local function barName(id) id=id=="dashboard" and "original" or id;return bars[id] and id end
    -- Some bars have only a closed form, so they cannot be the open one.
    local function openName(id) id=barName(id);return id and (id=="original" or bars[id].open) and id end
    M.open=openName(saved.open) or "capsules"
    M.closed=barName(saved.closed) or M.open
    -- True when the action is one of these and its value is good.
    function M.act(a,v)
        if a=="look" and type(v)=="string" then
            -- One tap changes the bar as well. Leaving returns to the bar before it.
            local own,mine=themeBar(v),themeBar(M.look)
            if own then
                M.before=M.before or M.open.." "..M.closed
                M.open,M.closed=own,own
            elseif mine and M.before then
                local open,closed=M.before:match("^(%S+) ?(%S*)$")
                -- A bar you picked by hand inside the theme stays.
                if M.open==mine then M.open=openName(open) or "capsules" end
                if M.closed==mine then M.closed=barName(closed) or M.open end
                M.before=nil
            end
            M.look=v
        elseif a=="layout" and barName(v) then
            M.open=openName(v) or M.open;M.closed=M.open
        elseif a=="openBar" and openName(v) then M.open=openName(v)
        elseif a=="closedBar" and barName(v) then M.closed=barName(v)
        else return false end
        return true
    end
    -- Set what was saved before: look, before (false for none), open and closed.
    function M.put(t)
        if t.look then M.look,M.before=t.look,t.before or nil end
        M.open,M.closed=openName(t.open) or M.open,barName(t.closed) or M.closed
    end
    return M
end
