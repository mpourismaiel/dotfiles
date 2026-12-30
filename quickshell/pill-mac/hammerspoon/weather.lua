-- Send public city coordinates only. No account or device location data.
return function(emit)
    local custom=hs.settings.get("pill.city")
    local zone,city,report,last,attempt,candidates=nil,nil,nil,0,0,{}
    local serial,queryID=0,0
    local function fetch(url,done)
        hs.http.asyncGet(url,{},function(code,body)
            if code~=200 then done(nil);return end
            local ok,value=pcall(hs.json.decode,body)
            done(ok and value or nil)
        end)
    end
    local function forecast()
        serial=serial+1
        local token=serial
        local url=string.format("https://api.open-meteo.com/v1/forecast?latitude=%.3f&longitude=%.3f",city.latitude,city.longitude)
            .."&current=temperature_2m,apparent_temperature,relative_humidity_2m,weather_code,wind_speed_10m"
            .."&daily=sunrise,sunset,temperature_2m_max,temperature_2m_min,weather_code&timezone=auto&forecast_days=5"
        fetch(url,function(data)
            if serial~=token then return end
            if data and data.current and data.daily and data.daily.time and data.current.time then
                report=data
                last=os.time()
            else data=nil end
            emit("weatherUpdate",{city=city.name,manual=custom~=nil,report=report,updated=last,offline=not data})
        end)
    end
    local function search(name,automatic)
        queryID=queryID+1
        local id=queryID
        fetch("https://geocoding-api.open-meteo.com/v1/search?count=6&language=en&name="..hs.http.encodeForQuery(name),function(data)
            if id~=queryID then return end
            local results=data and data.results or {}
            if automatic then
                for _,r in ipairs(results) do
                    if r.timezone==zone then city=r;forecast();return end
                end
                emit("weatherUpdate",{offline=true})
            else
                candidates=results
                local names={}
                for i,r in ipairs(results) do names[i]=r.name..", "..(r.admin1 or r.country or "").." "..(r.country_code or "") end
                emit("weatherChoices",{names=names})
            end
        end)
    end
    return function(action,v)
        if action=="findCity" and type(v)=="string" and #v<=150 then search(v,false);return end
        if action=="city" then
            if v=="auto" then custom=nil;hs.settings.clear("pill.city")
            elseif candidates[tonumber(v)] then
                local r=candidates[tonumber(v)]
                custom={name=r.name,latitude=r.latitude,longitude=r.longitude}
                hs.settings.set("pill.city",custom)
            else return end
            queryID=queryID+1
            city=nil
        elseif action=="weather" then
            if v~=zone then zone=v;city=nil;queryID=queryID+1
            elseif os.time()-attempt< (report and 900 or 90) then return end
        elseif action~="forecast" then return end
        attempt=os.time()
        if not city then
            report=nil;last=0;serial=serial+1
            city=custom
        end
        if city then forecast()
        elseif zone then search(zone:match("[^/]+$"):gsub("_"," "),true) end
    end
end
