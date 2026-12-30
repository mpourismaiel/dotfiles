-- Screen recording with the Mac's own recorder, with the microphone and a webcam circle.
return function(hs,jobs,selectRegion,changed,saved)
    local api={}
    local state={}
    local task,cam
    local folder=os.getenv("HOME").."/Movies"
    local function publish(text) state.text=text;changed(state) end
    local function closeCam() if cam then local w=cam;cam=nil;w:hide();jobs.camGone=hs.timer.doAfter(1,function() w:delete() end) end end
    -- The circle sits in a corner of the recorded area, so it is part of the film.
    local function openCam(area)
        local size=math.max(120,math.min(200,area.h/3))
        cam=hs.webview.new({x=area.x+area.w-size-16,y=area.y+area.h-size-16,w=size,h=size},{})
        cam:windowStyle({"borderless","nonactivating"}):transparent(true):shadow(false)
            :level(hs.drawing.windowLevels.overlay):behaviorAsLabels({"canJoinAllSpaces","fullScreenAuxiliary","stationary"})
        cam:html([[<!doctype html><style>html,body{margin:0;height:100%;background:transparent}video{width:100%;height:100%;object-fit:cover;border-radius:50%;transform:scaleX(-1)}</style>
<video autoplay muted playsinline></video><script>navigator.mediaDevices.getUserMedia({video:{width:640,height:640}}).then(s=>document.querySelector("video").srcObject=s)</script>]],"https://localhost/")
        cam:show()
    end
    -- macOS asks once for each. The person answers, then records.
    local function allowed(want)
        if want.mic and hs.microphoneState and not hs.microphoneState() then hs.microphoneState(true);return "microphone" end
        if want.cam and hs.cameraState and not hs.cameraState() then hs.cameraState(true);return "camera" end
    end
    local function begin(area,whole,want)
        local file=folder.."/Pill "..os.date("%Y-%m-%d at %H.%M.%S")..".mov"
        local args={"-v","-x"}
        if want.mic then args[#args+1]="-g" end
        if not whole then args[#args+1]=string.format("-R%d,%d,%d,%d",math.floor(area.x),math.floor(area.y),math.floor(area.w),math.floor(area.h)) end
        args[#args+1]=file
        if want.cam then openCam(area) end
        task=hs.task.new("/usr/sbin/screencapture",function(code,out,err)
            task=nil;closeCam()
            state.started=nil
            if (hs.fs.attributes(file,"size") or 0)>0 then
                state.file=file;publish("Saved in Movies");saved(file)
            else publish("Nothing was recorded. Check Screen Recording access.") end
        end,args)
        if task and task:start() then
            state.started=os.time()
            publish()
        else task=nil;closeCam();publish("Could not start recording") end
    end
    function api.start(want)
        if task or jobs.selector then return end
        want=type(want)=="table" and want or {}
        if hs.screenRecordingState and not hs.screenRecordingState() then
            return publish("Enable Screen Recording for Hammerspoon in Privacy & Security.")
        end
        local missing=allowed(want)
        if missing then return publish("Allow the "..missing..", then press Record again.") end
        if want.area then
            selectRegion(jobs,function(_,rect,screen)
                if not rect then return publish() end
                local f=screen:fullFrame()
                begin({x=f.x+rect.x,y=f.y+rect.y,w=rect.w,h=rect.h},false,want)
            end,"Drag over the area to record   ·   Esc to cancel")
        else begin(hs.screen.primaryScreen():fullFrame(),true,want) end
        return true
    end
    -- An interrupt lets the recorder finish the file. Killing it would lose the film.
    function api.stop() if task then task:interrupt() end end
    function api.on() return task~=nil end
    function api.state() return state end
    function api.file() return state.file end
    return api
end
