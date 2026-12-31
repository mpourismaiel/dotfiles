-- A small JSON reader for tests that run without Hammerspoon's hs.json.
return {decode=function(text)
    local at=1
    local value
    local function skip() at=text:find("%S",at) or #text+1 end
    local function word()
        local out={}
        at=at+1
        while true do
            local c=text:sub(at,at)
            if c=='"' then at=at+1;return table.concat(out) end
            if c=="\\" then
                local e=text:sub(at+1,at+1)
                if e=="u" then out[#out+1]=utf8.char(tonumber(text:sub(at+2,at+5),16));at=at+6
                else out[#out+1]=({n="\n",t="\t",r="\r",b="\b",f="\f"})[e] or e;at=at+2 end
            else out[#out+1]=assert(c~="" and c,"an open string");at=at+1 end
        end
    end
    local function group(close,item)
        local out={}
        at=at+1;skip()
        while text:sub(at,at)~=close do
            item(out);skip()
            local c=text:sub(at,at)
            if c=="," then at=at+1;skip() else assert(c==close,"expected "..close.." at "..at) end
        end
        at=at+1
        return out
    end
    function value()
        skip()
        local c=text:sub(at,at)
        if c=='"' then return word() end
        if c=="{" then return group("}",function(t) local k=word();skip();at=at+1;t[k]=value() end) end
        if c=="[" then return group("]",function(t) t[#t+1]=value() end) end
        for name,v in pairs({["true"]=true,["false"]=false}) do if text:sub(at,at+#name-1)==name then at=at+#name;return v end end
        if text:sub(at,at+3)=="null" then at=at+4;return nil end
        local n=assert(text:match("^-?[%d.eE+-]+",at),"no value at "..at)
        at=at+#n
        return math.tointeger(tonumber(n)) or tonumber(n)
    end
    return value()
end}
