return function(emit,jobs,show,copy,editor,selectRegion,config)
    config=config or {}
    local shown={}
    for _,name in ipairs(config.activityApps or {"Emacs","iTerm2","Terminal","Code","Claude"}) do shown[name]=true end
    local active={}
    local home=os.getenv("HOME")
    local function result(kind,text,extra)
        local data=extra or {}
        data.kind=kind;data.text=text
        emit("utilityUpdate",data)
    end
    local function run(key,path,args,finish)
        if active[key] then return end
        local task
        local chunks={}
        local function done(code,out)
            if task then jobs[task]=nil end
            local cancelled=active[key]==false
            active[key]=nil
            chunks[#chunks+1]=out or ""
            finish(code,table.concat(chunks),cancelled)
        end
        task=hs.task.new(path,done,function(_,out) chunks[#chunks+1]=out;return true end,args)
        if not task then return done(1) end
        active[key]=task;jobs[task]=true
        if not task:start() then done(1) end
    end
    local function devices()
        local rows={}
        for _,kind in ipairs({"Input","Output"}) do
            local current=hs.audiodevice["default"..kind.."Device"]()
            for _,d in ipairs(hs.audiodevice["all"..kind.."Devices"]()) do
                local mute=d[kind:lower().."Muted"](d)
                rows[#rows+1]={kind=kind,name=d:name(),uid=d:uid(),active=current and d:uid()==current:uid(),
                    mutable=mute~=nil,muted=mute}
            end
        end
        local ok,brightness=pcall(function() return hs.screen.primaryScreen():getBrightness() end)
        result("Devices","",{devices=rows,brightness=ok and brightness or nil})
    end
    local audio
    local function voice()
        if audio then return end
        if hs.microphoneState and not hs.microphoneState() then
            hs.microphoneState(true)
            return result("Voice","Allow the microphone, then press Start again.")
        end
        local file=os.tmpname()
        audio=file
        result("Voice","Recording · stops automatically after five minutes")
        run("Voice","/opt/homebrew/bin/rec",{"--clobber","-q","-r","16000","-c","1","-b","16","-t","wav",file,"trim","0","300"},function(code,_,cancelled)
            local function clean() os.remove(file);audio=nil end
            if cancelled or (hs.fs.attributes(file,"size") or 0)<2048 then
                clean();return result("Voice",cancelled and "Cancelled" or "No audio. Check microphone access.")
            end
            result("Voice","Transcribing locally…")
            run("Transcript","/opt/homebrew/bin/whisper-cli",{"-m",home.."/Library/Application Support/Pill/ggml-base.bin","-l","auto","-nt","-np","-f",file},function(c,text,stopped)
                clean()
                if stopped then return result("Voice","Cancelled") end
                if c~=0 or not text:find("%S") then return result("Voice","No transcript returned.") end
                copy(text)
                result("Voice","Copied transcript",{transcript=text})
            end)
        end)
    end
    return function(a,v)
        if a=="brightness" then
            local screen=hs.screen.primaryScreen()
            if screen:getBrightness() then screen:setBrightness(math.max(0,math.min(1,v))) end
            devices()
        elseif a=="audioDevice" then
            local d=hs.audiodevice.findDeviceByUID(v.uid)
            if d and (v.kind=="Input" or v.kind=="Output") then
                if v.mute then d["set"..v.kind.."Muted"](d,not v.muted)
                else d["setDefault"..v.kind.."Device"](d) end
            end
            devices()
        elseif a=="media" and type(v)=="table" then
            local player=v.player
            if player~="Music" and player~="Spotify" then return end
            local cmd=({"previous track","playpause","next track",""})[v.command+1]
            if not cmd then return end
            if not hs.application.get(player=="Music" and "com.apple.Music" or "com.spotify.client") then
                return result("Player",player.." is not running")
            end
            local script='tell application "'..player..'"\n'..cmd..[[

                delay 0.2
                if player state is stopped then return "Stopped"
                return (name of current track) & " · " & (artist of current track) & " · " & (player state as text)
            end tell]]
            run("Player","/usr/bin/osascript",{"-e",script},function(code,out)
                result("Player",code==0 and out or "Check playback and Automation access")
            end)
        elseif a=="media" then
            local key=({"PREVIOUS","PLAY","NEXT"})[v+1]
            if key then for _,down in ipairs({true,false}) do hs.eventtap.event.newSystemKeyEvent(key,down):post() end end
        elseif v=="Devices" then devices()
        elseif v=="Review" or v=="CopyRegion" or v=="Record" then
            if hs.screenRecordingState and not hs.screenRecordingState() then
                return result("Capture","Enable Screen Recording for Hammerspoon in Privacy & Security.")
            end
            show("idle")
            jobs.review=hs.timer.doAfter(.65,function()
                if v=="Record" then
                    return run("Toolbar","/usr/bin/open",{"-b","com.apple.screenshot.launcher"},function(code)
                        if code~=0 then hs.eventtap.keyStroke({"cmd","shift"},"5") end
                    end)
                end
                selectRegion(jobs,function(image)
                    if not image then
                        show("tools")
                        result("Capture","Cannot capture the selection. Check Screen Recording access.")
                    elseif v=="Review" then
                        show("tools")
                        emit("reviewCapture",image:encodeAsURLString())
                    elseif hs.pasteboard.writeObjects(image) then hs.alert.show("Region copied")
                    else hs.alert.show("Could not copy region") end
                end)
            end)
        elseif v=="Activity" then
            local lines={}
            for _,app in ipairs(hs.application.runningApplications()) do
                local name=app:name()
                if shown[name] then lines[#lines+1]=name.." · running" end
            end
            local function publish(reply)
                result(v,table.concat(lines,"\n"),reply)
            end
            if editor then editor({action="activity"},publish) else publish() end
        elseif v=="Storage" then
            result(v,"Reading folder sizes…")
            local folders={"-sh"}
            for _,name in ipairs(config.storageFolders or {"Downloads","Desktop","Documents","Library/Caches"}) do folders[#folders+1]=home.."/"..name end
            run(v,"/usr/bin/du",folders,function(c,out,stop)
                result(v,stop and "Stopped" or out..(c~=0 and "\nSome folders inaccessible." or ""))
            end)
        elseif v=="Updates" then
            result(v,"Checking Homebrew and macOS…")
            run(v,"/bin/sh",{"-c",[[echo Homebrew; HOMEBREW_NO_AUTO_UPDATE=1 /opt/homebrew/bin/brew outdated --verbose || echo 'Homebrew unavailable'; echo macOS; /usr/sbin/softwareupdate --list]]},function(c,out,stop)
                result(v,stop and "Stopped" or out..(c~=0 and "\nCheck failed." or ""))
            end)
        elseif v=="Voice" then voice()
        elseif v=="Stop" and active.Voice then active.Voice:interrupt()
        elseif v=="StopStorage" or v=="StopUpdates" or v=="Cancel" then
            local key=v=="Cancel" and (active.Voice and "Voice" or "Transcript") or v:sub(5)
            local task=active[key]
            if task then active[key]=false;task:terminate() end
        end
    end
end
