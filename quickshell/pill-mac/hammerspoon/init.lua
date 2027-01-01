require("hs.ipc")
-- Resolve the checkout even when init.lua is a symbolic link.
local source = debug.getinfo(1, "S").source:sub(2)
local root = hs.fs.pathToAbsolute(source):match("(.*/)")
local function read(file)
    local f = assert(io.open(root .. file, "rb"))
    local body = f:read("*a")
    f:close()
    return body
end

-- Pages, styles and sizes come from the folder both Pills share.
local assets=root.."../../pill-ui/"
local ui=dofile(root.."ui.lua")(assets,hs.json.decode,hs.base64.encode)
local config = hs.fs.attributes(root .. "local.lua") and dofile(root .. "local.lua") or {}
local apps = config.apps or {"Firefox", "Visual Studio Code", "iTerm", "Hammerspoon"}
local icons, ids, launchIDs = {}, {}, {}
for i, app in ipairs(apps) do
    local info = hs.application.infoForBundlePath("/Applications/" .. app .. ".app")
    info=info or hs.application.infoForBundlePath(os.getenv("HOME").."/Applications/"..app..".app")
    ids[i] = info and info.CFBundleIdentifier or app
    launchIDs[i]=ids[i]
    if app=="Firefox" and config.firefoxRoutes then ids[i]="org.mozilla.firefox" end
    local img = hs.image.imageFromAppBundle(ids[i])
    icons[i] = img and img:setSize({w=64,h=64}):encodeAsURLString() or ""
end

-- Reuse the event-driven window index instead of rebuilding it on every click.
if not config.headless and hs.accessibilityState() then
    local filter=hs.window.filter.default
    if filter.keepActive then filter:keepActive() end
end
local scanWindows,focusWindow=dofile(root.."windows.lua")(hs,ids)
local private=hs.settings.get("pill.presentation")==true and not config.headless
local activeContext=nil
local workspace
local selectedApp=1
local port = hs.webview.usercontent.new("pill")
local view = hs.webview.new({x=0,y=0,w=1,h=1}, {}, port)
view:windowStyle({"borderless"}):transparent(true):shadow(false):allowTextEntry(true)
    :allowNewWindows(false):level(hs.drawing.windowLevels.status + 1)
    :behaviorAsLabels({"canJoinAllSpaces", "fullScreenAuxiliary", "stationary"})
local state = hs.settings.get("pill.entries") or {}
local alerts, jobs = {}, {}
local support=os.getenv("HOME").."/Library/Application Support/Pill"
if not config.headless then hs.fs.mkdir(support) end
local usage=config.usage and not config.headless and dofile(root.."usage.lua")(hs,support.."/usage.jsonl",function()
    local context=config.contexts and workspace.context(hs.spaces.focusedSpace())
    return context and context.account
end,function()
    local since=pill and pill.testing and hs.fs.attributes(pill.testing,"modification")
    return since and os.time()-since<3600
end)
local editor=config.emacs and not config.headless and dofile(root.."editor.lua")(root,jobs)
-- The same names go to emacs/setup.sh. A project belongs to one workspace.
local orgs=type(config.emacs)=="table" and config.emacs or {workspaces={"Personal","Work"}}
workspace=dofile(root.."workspace.lua")(hs,config,jobs)
local routes=not config.headless and hs.settings.get("pill.alertRoutes") or {}
for app,label in pairs(config.notificationApps or {}) do if not routes[app] then routes[app]=label end end
local later=not config.headless and hs.settings.get("pill.later") or {}
local art={}
local function appIcon(name)
    if not name or name=="Pill" or config.headless then return end
    if art[name] then return art[name] end
    local id=({Slack="com.tinyspeck.slackmacgap",Teams="com.microsoft.teams2",["Microsoft Teams"]="com.microsoft.teams2",
        Mattermost="Mattermost.Desktop",Mail="com.apple.mail"})[name]
    local app=hs.application.get(name)
    local ok,image=pcall(hs.image.imageFromAppBundle,(app and app:bundleID()) or id or name)
    if not ok then return end
    if image then art[name]=image:setSize({w=56,h=56}):encodeAsURLString() end
    return art[name]
end
local focus
-- What Open does for an alert: its Pill page, or the app that sent it.
local function opens(a)
    if a.page then return "Open" end
    if a.app and a.app~="Pill" and a.app~="macOS" then return "Open" end
end
-- Take the alerts with these ids out of a list, in the order they had.
local function take(from,ids)
    local wanted,taken={},{}
    for _,id in ipairs(ids) do wanted[id]=true end
    for i=#from,1,-1 do if wanted[from[i].id] then table.insert(taken,1,table.remove(from,i)) end end
    return taken
end
local function inInbox(id) for _,a in ipairs(alerts) do if a.id==id then return true end end end
local function visibleAlerts(filter)
    local rows={}
    if private then return rows end
    for i,a in ipairs(alerts) do
        local account=routes[a.app] or a.account
        if filter=="All" or not account or account=="All" or (filter and filter==account) or (not filter and (not activeContext or activeContext.account==account)) then
            rows[#rows+1]={title=a.title,text=a.text,app=a.app,index=i,account=account,id=a.id,opens=a.link and "Join" or opens(a),kind=a.kind,at=a.at}
        end
    end
    return rows
end
local page, ready = "idle", false
-- The bar has an open and a closed form. Both are ids from bars in themes.js.
local bars=ui.bars
-- The look and bars the user picked. Tests ask for theirs through config.
local picked=dofile(root.."bars.lua")(bars,ui.objectLooks,config.headless
    and {look=config.look or "editorial",open=config.layout or "original"}
    or {look=hs.settings.get("pill.look") or "editorial",open=hs.settings.get("pill.layout"),
        closed=hs.settings.get("pill.closed"),before=hs.settings.get("pill.layoutBefore")})
local function saveBar()
    if config.headless then return end
    hs.settings.set("pill.layout",picked.open);hs.settings.set("pill.closed",picked.closed)
    if picked.before then hs.settings.set("pill.layoutBefore",picked.before) else hs.settings.clear("pill.layoutBefore") end
end
-- The first page opened after the Mac starts plays its theme's short show.
local boot=not config.headless and hs.execute("/usr/sbin/sysctl -n kern.boottime"):match("sec = (%d+)")
local greet=boot and hs.settings.get("pill.greeted")~=boot
local pinned=not config.headless and hs.settings.get("pill.pinned")==true
local geometry,overlay,bottom,previousApp,launcher,surface={}
local function alertIcons()
    local result={}
    if page=="inbox" and not private then
        for _,items in ipairs({alerts,later}) do
            for _,a in ipairs(items) do if a.app then result[a.app]=appIcon(a.app) end end
        end
    end
    return result
end
local width,height,resizeTimer
local fit -- the size that the open page asked for, see fitWindows in windows.js

local function emit(fn, data)
    if fn=="accountUpdate" then workspace.mail=data.mail end
    if ready then view:evaluateJavaScript(fn .. "(" .. hs.json.encode({data}) .. "[0])") end
end
local activity=config.projectRoots and config.authors and dofile(root.."activity.lua")(root,config,jobs,emit)
local sync=dofile(root.."accounts.lua")(root,assets,config.accounts,emit,not config.headless and {
    get=function() return hs.settings.get("pill.workEvents") end,
    set=function(v) hs.settings.set("pill.workEvents",v) end})
local weather=dofile(root.."weather.lua")(emit)
local quick=dofile(root.."quick.lua")(hs,emit,jobs)
local function batteryState()
    local percent=hs.battery.percentage()
    local valid=percent and percent>=0
    return {level=valid and math.min(100,percent) or nil,
            charging=hs.battery.isCharging()==true, source=hs.battery.powerSource(),
            full=hs.battery.isCharged()==true, draining=(hs.battery.amperage() or 0)<0}
end
local function updateBattery()
    if page=="home" or page=="tray" then emit("paintBattery",batteryState()) end
end
local habitHints,suggest
local journal=not config.headless and hs.settings.get("pill.journal") or {}
local function refresh()
    local running, active = {}, hs.application.frontmostApplication()
    if page=="home" then
        local live = {}
        for _,app in ipairs(hs.application.runningApplications()) do
            live[app:bundleID() or ""] = app == active and 2 or 1
        end
        for i,id in ipairs(ids) do running[i] = live[id] or 0 end
    end
    local spaces, focused = {}, 0
    if (page=="home" or page=="windows") and hs.accessibilityState() then
        spaces = hs.spaces.spacesForScreen(hs.screen.primaryScreen()) or {}
        focused = hs.spaces.focusedSpace()
    end
    if config.contexts and not config.headless then activeContext=workspace.context(hs.spaces.focusedSpace()) end
    local output = hs.audiodevice.defaultOutputDevice()
    local rows,extras,desktops={},{},{}
    if page=="windows" and not private then
        rows,extras=scanWindows()
        for i,id in ipairs(spaces) do desktops[i]={id=id,regular=hs.spaces.spaceType(id)=="user",account=(workspace.context(id) or {}).name} end
    end
    for _,a in ipairs(later) do a.opens=a.link and "Join" or opens(a) end
    emit("update", {suggest=suggest and suggest.page(private),hints=habitHints and page=="tools" and not private and habitHints.list() or {},journal=not private and journal or {},page=page, width=width,height=height,theme=hs.settings.get("pill.theme") or "own",look=picked.look,layout=geometry.mode,bar=geometry.bar,openBar=picked.open,closedBar=picked.closed,greet=geometry.greet,pinned=pinned,dock=geometry.dock,panel=geometry.panel,room=geometry.room, spaces=spaces, focused=focused, entries=state,hasPR=config.githubOwner~=nil,orgEnabled=editor and orgs or false, apps=apps, appKeys=ids, running=running,
        tabs=not private and (page=="windows" or page=="inbox") and workspace.tabs or {},tabStatus=workspace.status,private=private,manualMove=hs.host.operatingSystemVersion().major>=27,contexts=config.contexts,meetingZone=config.meetingZone,context=activeContext,windows=rows,extras=extras,desktops=desktops,selectedApp=selectedApp,
        icons=(page=="home" or page=="windows") and icons or {}, alertIcons=alertIcons(),focus=focus and focus.state() or {},alerts=visibleAlerts("All"),later=not private and later or {},routes=routes, battery=batteryState(),
        volume=output and output:volume() or 0,
        capture=config.clipboard == true})
end
local lastX,lastY,show,lastApp,clips
local hang=not config.headless and dofile(root.."hang.lua")(hs) or nil
local hoverSince,hoverOpened,hovering
-- True when a point is on the capsules or on the open page.
local function inside(p)
    local dx,y=p.x-geometry.center,p.y-view:frame().y
    local x=math.abs(dx)
    if geometry.mode=="dashboard" then return x<=width/2-34 and y>=0 and y<height end
    if y>=0 and y<geometry.dock.h then return dx>=geometry.dock.left and dx<=geometry.dock.left+geometry.dock.w end
    return page~="home" and page~="idle" and x<=geometry.panel.w/2 and y>=0 and y<height
end
local pointer=hs.timer.new(.05,function()
    local p=hs.mouse.absolutePosition()
    if picked.open~="original" and not config.headless then
        -- A resting bar opens on a short hover and folds again after leaving.
        local over=inside(p)
        if (page=="idle" and over) or (page=="home" and hoverOpened and not over and not pinned) then
            hoverSince=hoverSince or hs.timer.secondsSinceEpoch()
            local waited=hs.timer.secondsSinceEpoch()-hoverSince
            if page=="idle" and waited>ui.hover.open then hoverSince=nil;hovering=true;show("home");hovering=false;hoverOpened=true
            elseif page=="home" and waited>ui.hover.close then show("idle") end
        else hoverSince=nil end
        if page=="idle" then return end
    end
    if p.x==lastX and p.y==lastY then return end
    lastX,lastY=p.x,p.y
    local f=view:frame()
    emit("trackPointer",{p.x-f.x,p.y-f.y})
end)
-- After a reload macOS gives the keyboard to the deck, which is Hammerspoon's other
-- window, unless this one is shown again first.
local function takeKeyboard()
    hs.focus()
    view:show()
    local window=view:hswindow()
    if window then window:focus() end
end
-- Put the window where the page that is open goes.
local function arrange()
    local screen = hs.screen.primaryScreen()
    local f = screen:fullFrame()
    local bar = config.barHeight or math.max(24, math.min(38, screen:frame().y-f.y))
    -- Only the built-in display has a camera to keep clear.
    local id=page=="idle" and picked.closed or picked.open
    local shape=bars[id]
    local camera = config.cameraWidth or ((screen:name() or ""):find("Built%-in") or id~="capsules" and id~="satellites") and ui.camera or 12
    geometry=ui.geometry({page=page,bar=id,look=picked.look,screen=f,height=bar,camera=camera,fit=fit})
    geometry.bar,geometry.center=id,f.x+f.w/2
    width,height=geometry.width,geometry.height
    local shift=geometry.shift
    if greet and page~="idle" and page~="launcher" and not (page=="home" and geometry.mode=="capsules") then
        geometry.greet,greet=true,false
        hs.settings.set("pill.greeted",boot)
    end
    if hang then hang.place(page=="idle" and shape.hang and id or nil,f.x+f.w/2,f.y+height) end
    if focus then focus.place(height) end
    -- Reserve room for the whole animation. Release the transparent margins
    -- after a collapse so the desktop remains clickable.
    if resizeTimer then resizeTimer:stop(); resizeTimer=nil end
    local old=view:frame()
    local function place(w,h)
        view:frame({x=f.x+(f.w-w)/2+shift, y=f.y,w=w,h=h})
    end
    if shift==0 and (old.w>width or old.h>height) then
        place(math.max(old.w,width),math.max(old.h,height))
        resizeTimer=hs.timer.doAfter(.53,function() place(width,height) end)
    else place(width,height) end
end
function show(name)
    if not ui.sizes[name] then return end
    if name=="idle" and pinned and picked.open~="original" and picked.open~="fan" then name="home" end
    hoverOpened,hoverSince=false,nil
    local wasHover=name=="home" and hovering
    if (name=="launcher" or name=="clipboard") and page~=name and not config.headless then
        local front=hs.application.frontmostApplication()
        -- Clicking a capsule can already have made Hammerspoon the front app.
        previousApp=front and front:bundleID()~=hs.processInfo.bundleID and front or lastApp
    end
    if focus and (private or name=="inbox") then focus.close() end
    -- Give the keyboard back when the launcher closes without launching.
    local back=(page=="launcher" or page=="clipboard") and (name=="idle" or name=="home") and previousApp
    if back then
        previousApp=nil
        jobs.focusBack=hs.timer.doAfter(.05,function() back:activate() end)
    end
    if usage then usage.page(name,wasHover and "hover" or nil) end
    if name~=page then fit=nil end
    page = name
    if page=="home" or (picked.open~="original" and not config.headless) then
        lastX,lastY=nil,nil
        pointer:start()
    else pointer:stop() end
    arrange()
    refresh()
    if name=="launcher" and launcher then
        launcher.open()
        if not config.headless then takeKeyboard() end
    end
    if not private and (name=="windows" or name=="inbox") then
        workspace.read(function() if page==name and not private then refresh() end end)
        sync()
    end
    if editor and not private and (name=="calendar" or name=="agenda" or name=="clock" or name=="done") then
        editor({action="tasks"},function(rows) if not private then emit("orgUpdate",{rows=rows,failed=not rows}) end end)
    end
    if name=="clipboard" and clips and not private then emit("historyRows",clips.rows()) end
end

local openAlert
if not config.headless then
    local function surfacePage(file)
        return (read(file):gsub("@tokens",function() return ui.styles("tokens","suggest") end))
    end
    overlay=dofile(root.."overlay.lua")(hs,surfacePage("overlay.html"),function(...) openAlert(...) end,function(what,id)
        if id=="suggest" and suggest then
            if what=="shown" then suggest.shown() elseif what=="no" then suggest.act("no") end
            return
        end
        if id~="habits" or not habitHints then return end
        if what=="shown" then habitHints.shown() else habitHints.answered() end
    end)
    -- Short messages from every part use the Pill's own strip, not Hammerspoon's box.
    local box=hs.alert.show
    hs.alert.show=function(text,...)
        if type(text)~="string" then return box(text,...) end
        overlay.place(height)
        overlay.change({kind="note",text=text})
    end
    focus=dofile(root.."focus.lua")(hs,overlay,appIcon)
end
-- more: kind, label, button, page, link, key, stay and keep, which has no time limit.
-- An alert with the key of an earlier one replaces it.
local function notify(title,text,app,id,account,origin,more)
    -- WhatsApp's name starts with an invisible direction mark, so nothing would find it.
    app=app and app:gsub("\226\128[\142\143\170-\174]",""):gsub("\226\129[\166-\169]","") or "Pill"
    local item={title=title,text=text,app=app,account=account,id=id or hs.host.uuid(),at=os.time()}
    for k,v in pairs(more or {}) do item[k]=v end
    if item.key then for i=#alerts,1,-1 do if alerts[i].key==item.key then table.remove(alerts,i) end end end
    table.insert(alerts,1,item)
    alerts[201]=nil
    if page=="home" or page=="inbox" or page=="idle" then refresh() else emit("updateAlerts",visibleAlerts("All")) end
    -- The watcher saw an actual macOS banner. Keep the inbox copy only.
    if origin=="macOS" then return end
    if focus and not private then
        local account=routes[item.app] or item.account
        local current=activeContext and activeContext.account
        if focus.allowed(item,account,current) then
            -- A meeting shows its name on every desktop, or it would not be a reminder.
            if item.kind~="meeting" and account and account~="All" and current~=account then
                item={app=item.app,title=account,text="New notification",id=item.id}
            end
            focus.show(item,height)
        end
    end
end
local ownChange
-- Asleep, recording, or a meeting is on. Filled in once those parts exist.
local habitsWait=function() return true end
habitHints=config.usage and not config.headless and dofile(root.."habits.lua")(hs,root,notify,function()
    local out={}
    for _,h in ipairs(journal and journal.habits or {}) do out[#out+1]=h.name end
    return out
end,{
    blocked=function() return private or habitsWait() or suggest and suggest.up() end,
    allowed=function(item) return focus.allowed(item,nil,activeContext and activeContext.account) end,
    visible=function() return focus.visible() end,
})
suggest=not config.headless and dofile(root.."suggest.lua")(hs,{
    script=assets.."suggestions.py",record=habitHints and true,
    state=function()
        local names={}
        for id,bar in pairs(bars) do names[id]=bar.name end
        -- Original has its own dashboard, and One side has nothing left of the notch.
        return {tiles=ui.tiles,dock=picked.open~="original" and picked.open~="side",look=picked.look,bar=picked.open,looks=ui.lookNames,bars=names}
    end,
    now=function() return {look=picked.look,theme=hs.settings.get("pill.theme") or "own",open=picked.open,closed=picked.closed,before=picked.before} end,
    put=function(t) picked.put(t);if t.look then hs.settings.set("pill.look",t.look);hs.settings.set("pill.theme",t.theme) end saveBar() end,
    act=function(a,v)
        if not picked.act(a,v) then return end
        if a=="look" then hs.settings.set("pill.look",v);hs.settings.set("pill.theme","own") end
        saveBar()
    end,
    draw=function(s) emit("suggestDraw",s) end,
    show=function(card) focus.show(card,height) end,
    drop=function() overlay.drop("suggest") end,
    changed=function() show(page) end,
    blocked=function() return private or habitsWait() end,
    allowed=function(item) return focus.allowed(item,nil,activeContext and activeContext.account) end,
    visible=function() return focus.visible() end,
    here=function() return habitHints and habitHints.here() end,
}) or nil
-- The app that was in front when something was copied.
local function frontApp()
    local app=hs.application.frontmostApplication()
    return app and app:bundleID()==hs.processInfo.bundleID and lastApp or app
end
clips=config.clipboard and dofile(root.."clips.lua")(hs,{limit=config.clipboardItems,ignore=config.clipboardIgnore,
    dir=config.clipboardSave and not config.headless and support.."/clipboard" or nil,front=not config.headless and frontApp or nil}) or nil
local function capture()
    if hs.pasteboard.changeCount()==ownChange then return end
    if clips.capture() and page=="clipboard" and not private then emit("historyRows",clips.rows()) end
end
-- Paste into the app that had the keyboard, once it has it again.
local function pasteBack(target)
    if not hs.accessibilityState() then hs.alert.show("Copied. Allow Hammerspoon in Accessibility to paste") return end
    local tries=0
    jobs.paste=hs.timer.doEvery(.05,function()
        tries=tries+1
        local ready=not target or target:isFrontmost()
        if ready or tries>20 then jobs.paste:stop() end
        -- Key 9 is V on every layout.
        if ready then hs.eventtap.keyStroke({"cmd"},9) end
    end)
end
local function clipAction(verb,id)
    if verb=="copy" or verb=="paste" or verb=="plain" then
        if not clips.use(id,verb=="plain") then hs.alert.show("Could not copy that") return end
        ownChange=hs.pasteboard.changeCount()
        local target=previousApp
        show("idle")
        if verb~="copy" then pasteBack(target) end
        return
    elseif verb=="delete" then clips.remove(id)
    elseif verb=="pin" then clips.pin(id)
    elseif verb=="pause" then clips.pause()
    elseif verb=="skip" then clips.skip()
    elseif verb=="clear" or verb=="clearAll" then clips.clear(verb=="clearAll") end
    emit("historyRows",clips.rows())
end

local settings = {bluetoothAccess="settings.PrivacySecurity.extension?Privacy_Bluetooth", wifi="wifi-settings-extension", bluetooth="BluetoothSettings", battery="Battery-Settings.extension", sound="Sound-Settings.extension"}
-- System Settings uses a scheme without //, which hs.urlevent rejects.
local function openSettings(name)
    local url = "x-apple.systempreferences:com.apple." .. settings[name]
    local task
    local function finish(status)
        jobs[task] = nil
        if status ~= 0 then hs.alert.show("Could not open " .. name .. " settings") end
    end
    task = hs.task.new("/usr/bin/open", finish, {url})
    jobs[task] = true
    if not task:start() then finish(1) end
end

local switchDesktop=dofile(root.."desktops.lua")(hs)
local openAccount=dofile(root.."routes.lua")(hs,config,jobs,function() show("idle") end)
local changeContext=dofile(root.."contexts.lua")(hs,config,jobs,function(context)
    if not context then hs.alert.show("Firefox did not switch. Showing the selected inbox and tabs.") end
    refresh()
end)
local function textCopy(text)
    if hs.pasteboard.setContents(text) then ownChange=hs.pasteboard.changeCount() end
end
local lead=(tonumber(config.meetingLead) or 5)*60
local reminders=dofile(root.."reminders.lua")(config.headless and {get=function() end,set=function() end} or {
    get=function() return hs.settings.get("pill.meetingsTold") end,set=function(v) hs.settings.set("pill.meetingsTold",v) end},
function(m,stage,wait)
    local text=os.date("%H:%M",m.start)..(m.finish and m.finish>m.start and " – "..os.date("%H:%M",m.finish) or "")..(m.room and " · "..m.room or "")..(m.account and " · "..m.account or "")
    notify(m.title,text,nil,nil,m.account,nil,{kind="meeting",button=m.link and "Join",link=m.link,page="agenda",key=m.key,
        start=m.start,lead=lead,stay=stage=="soon" and 30 or 90})
end,lead)
local function joinMeeting(m)
    if usage then usage.action("join") end
    openAccount(m.account,m.link)
end
local function saveEntries(rows)
    state=rows;hs.settings.set("pill.entries",state);refresh()
end
-- Tick a task off, whether it lives here or in an Org file.
local function finishTask(t)
    if t.pos then
        if editor then editor({action="toggle",ws=t.ws,name=t.title,pos=t.pos,done=false},function(rows) if not private then emit("orgUpdate",{rows=rows,failed=not rows}) end end) end
        return
    end
    for _,e in ipairs(state) do
        if e.kind=="task" and not e.done and e.title==t.title and e.date==t.date then e.done=true;e.completed=os.time()*1000;break end
    end
    saveEntries(state)
end
-- The body of an alert opens where it came from. Its button does the thing itself,
-- and a circle in a list of tasks finishes that one.
function openAlert(id,act,finished)
    local item,index
    if id=="suggest" and suggest then
        if not act then suggest.opened();emit("openShelf","For you");show("appearance") return end
        local s=suggest.act("try")
        if s then overlay.change({kind="note",text=s.title..". Undo it in Appearance, For you."}) end
        return
    end
    if id=="habits" and habitHints then habitHints.answered() end
    for i,a in ipairs(alerts) do if a.id==id then item,index=a,i end end
    if not item then
        -- The habits card stays on the screen after the Inbox was cleared.
        if id=="habits" then emit("openTool","Habits");show("tools") elseif not finished then show("inbox") end
        return
    end
    if usage then usage.action("alert",finished and "done" or act and "button" or "open") end
    if finished then
        if item.due and item.due[finished] then finishTask(item.due[finished]) end
        return
    end
    table.remove(alerts,index)
    if act and item.link then refresh();joinMeeting(item) return end
    if item.page then if item.tool then emit("openTool",item.tool) end show(item.page) return end
    show("idle")
    local app=hs.application.get(item.app)
    if app then app:activate() elseif not hs.application.launchOrFocus(item.app) then show("inbox") end
end
-- Open tasks that are due, a few times a day. Tasks kept in Org count while Emacs runs.
local function remindTasks(asked)
    local today=os.date("%Y-%m-%d")
    local function post(rows)
        local due={}
        for _,list in ipairs({state,rows or {}}) do
            for _,t in ipairs(list) do
                if (list==rows or t.kind=="task") and not t.done and t.date and t.date~="" and t.date<=today then due[#due+1]=t end
            end
        end
        if #due==0 and asked and not private then hs.alert.show("No tasks due today") end
        if #due==0 or private then return end
        local shown,names={},{}
        for i=1,math.min(3,#due) do
            local d=due[i].date
            shown[i]={index=i,title=due[i].title,since=d<today and "since "..tonumber(d:sub(9))..os.date(" %b",os.time({year=d:sub(1,4),month=d:sub(6,7),day=d:sub(9,10)})) or nil}
            names[i]=due[i].title
        end
        notify(#due==1 and "Task for today" or #due.." tasks for today",table.concat(names," · "),nil,nil,nil,nil,
            {kind="tasks",page="agenda",key="tasks",stay=20,tasks=shown,due=due,more=#due>3 and #due-3 or nil})
    end
    if editor and hs.application.get("Emacs") then editor({action="tasks",passive=true},post) else post() end
end
local asleep=false
local function checkReminders()
    -- A pop-up behind the lock screen is seen by nobody. Wait for the unlock.
    if not config.headless and (asleep or (hs.caffeinate.sessionProperties() or {}).CGSSessionScreenIsLocked) then return end
    reminders.tick(os.time(),state)
    local times=config.taskReminders
    if times==nil then times={"10:00","13:00","16:00","19:00"} end
    if config.headless or not times then return end
    local slot=reminders.slot(os.time(),times,hs.settings.get("pill.taskReminded"))
    if slot then hs.settings.set("pill.taskReminded",slot);remindTasks() end
end
local shelf=dofile(root.."shelf.lua")(hs.pasteboard,os.time)
launcher=dofile(root.."launcher.lua")(hs,emit)
local selectRegion=dofile(root.."region.lua")
local utility=dofile(root.."tools.lua")(emit,jobs,show,textCopy,editor,selectRegion,config)
local connect=dofile(root.."connect.lua")(hs,emit,jobs)
local recorder=not config.headless and dofile(root.."record.lua")(hs,jobs,selectRegion,function(s)
    emit("utilityUpdate",{kind="Capture",started=s.started,file=s.file,text=s.text})
end,function(file)
    notify("Recording saved",file:match("[^/]+$"),nil,nil,nil,nil,{kind="note",page="tools",tool="Capture",key="recording",stay=10})
end) or nil
local function record(v)
    if not recorder then return end
    if v=="stop" then recorder.stop()
    elseif v=="open" or v=="show" then
        local file=recorder.file()
        if file and hs.fs.attributes(file) then
            show("idle")
            jobs.openFile=hs.task.new("/usr/bin/open",nil,v=="show" and {"-R",file} or {file}):start()
        end
    elseif type(v)=="table" and not recorder.on() then
        show("idle")
        -- The Pill folds first, so it is not in the way.
        jobs.record=hs.timer.doAfter(.65,function() if not recorder.start(v) then show("tools") end end)
    end
end
habitsWait=function()
    return asleep or recorder and recorder.on() or reminders.on(os.time(),state)
end
-- While another app captures the screen the Pill goes private by itself. The button still wins.
local hiddenByShare=false
local function sharing(on)
    if on and not private and not (recorder and recorder.on()) then
        private,hiddenByShare=true,true
        overlay.close();refresh()
        if bottom then bottom.reset() end
    elseif not on and hiddenByShare then
        private,hiddenByShare=false,false
        refresh()
    end
end
local function message(m)
    if type(m)~="table" then return end
    local a,v = m.action,m.value
    if usage and type(a)=="string" and not private then usage.action(a=="used" and "tool" or a,v,m.control) end
    if a=="ready" then
        ready=true
        -- First, so nothing that fails below can leave the Mac without its Pill.
        -- An alpha-zero window can still intercept clicks on macOS.
        if not config.headless then view:show() end
        show(page)
        sync()
    elseif a=="weather" or a=="findCity" or a=="city" or a=="forecast" then
        if not config.headless then weather(a,v) end
    elseif a=="sync" then
        if v=="calendar" or v=="mail" or v=="refresh" then sync(v) end
    elseif a=="org" and editor and not private and (page=="calendar" or page=="agenda" or page=="clock") then
        if v.action=="capture" then
            editor(v,function(rows) if not private then emit("taskSaved",{rows=rows,failed=not rows,ws=v.ws}) end end)
        elseif v.action=="open" or v.action=="add" then show("idle");editor(v,function() end)
        elseif v.action=="toggle" then editor(v,function(rows) emit("orgUpdate",{rows=rows,failed=not rows}) end) end
    elseif a=="join" and not private and (page=="home" or page=="meeting" or page=="calendar" or page=="agenda" or page=="clock") and type(v)=="table" then
        if not config.headless then openAccount(v.account,v.link) end
    elseif a=="webmail" or a=="webcalendar" then
        local account=(config.accounts or {})[tonumber(v)]
        local url=account and account.web and account.web[a=="webmail" and "mail" or "calendar"]
        if url and not config.headless then openAccount(account.label,url) end
    elseif a=="accounts" then
        show("idle")
        hs.task.new("/usr/bin/open",nil,{"x-apple.systempreferences:com.apple.Internet-Accounts-Settings.extension"}):start()
    elseif a=="presentation" then
        private,hiddenByShare=not private,false
        if not config.headless then hs.settings.set("pill.presentation",private) end
        show("home")
    elseif private and (a=="join" or a=="context" or a=="window") then return
    elseif a=="theme" and type(v)=="string" then hs.settings.set("pill.theme",v)
    elseif picked.act(a,v) then
        if a=="look" then
            if not config.headless then hs.settings.set("pill.look",v) end
            hs.settings.set("pill.theme","own")
        end
        saveBar();show(page)
    elseif a=="hang" and type(v)=="table" then if hang then hang.receive(v) end
    elseif a=="fit" and page=="windows" and type(v)=="table" and tonumber(v.w) and tonumber(v.h) then
        -- The page already has this size. Only a new width moves what the page places itself.
        local before=width
        fit={w=math.max(100,v.w),h=math.max(60,v.h)}
        arrange()
        if width~=before then refresh() end
    elseif a=="hangMove" then if hang then hang.move(13) end
    elseif a=="pin" and picked.open~="original" then
        pinned=not pinned
        if not config.headless then hs.settings.set("pill.pinned",pinned) end
        show(page)
    elseif a=="surface" and type(v)=="table" then
        surface=v
        if overlay then overlay.look(v) end
        if bottom then bottom.look(v) end
    elseif a=="launcherIcons" and page=="launcher" and type(v)=="table" then launcher.icons(v)
    elseif a=="launchPath" and page=="launcher" then
        previousApp=nil
        show("idle")
        if not launcher.launch(v) then hs.alert.show("Could not open that app") end
    elseif a=="open" then
        show(v)
    elseif a=="context" and (page=="windows" or page=="inbox") and not config.headless then
        local c=(config.contexts or {})[v]
        if v~=0 and not c then return end
        workspace.assign(hs.spaces.focusedSpace(),c)
        refresh()
        if c then changeContext(v) end
    elseif a=="tabFocus" and not private and (page=="windows" or page=="inbox") then
        show("idle");workspace.focus(v)
    elseif a=="tabsRefresh" and not private and page=="windows" then
        workspace.read(refresh);sync("refresh")
    elseif a=="missionControl" and page=="windows" and not config.headless then
        show("idle")
        hs.task.new("/usr/bin/open",nil,{"-a","Mission Control"}):start()
    elseif a=="windowAction" and page=="windows" and not private and type(v)=="table" then
        local ok,err=focusWindow(v.id,v.verb,v.destination)
        if not ok then hs.alert.show(err or "Window action unavailable") end
        jobs.windowRefresh=hs.timer.doAfter(.5,function()
            if ok and v.verb=="move" then
                local actual=hs.spaces.windowSpaces(v.id) or {}
                if actual[1]~=v.destination then hs.alert.show("Move failed. Use Mission Control.") end
            end
            if page=="windows" then refresh() end
        end)
    elseif a=="window" and page=="windows" then
        if focusWindow(tonumber(v)) then show("idle") else refresh() end
    elseif a=="launch" and apps[v] then
        local matches={}
        if not config.headless then
            for _,row in ipairs(scanWindows()) do
                if row.app==v then matches[#matches+1]=row end
            end
        end
        if apps[v]=="Firefox" and config.contexts and not private and #matches>0 then selectedApp=v;show("windows")
        elseif #matches>1 then selectedApp=v;show("windows")
        elseif #matches==1 then
            if focusWindow(matches[1].id) then show("idle") else show("windows") end
        else show("idle"); hs.application.launchOrFocusByBundleID(launchIDs[v]) end
    elseif a=="space" and hs.accessibilityState() then
        switchDesktop(v)
    elseif a=="quick" and (page=="home" or page=="tray") then
        if v=="battery" then updateBattery() else quick(v,m.control) end
    elseif a=="connect" and page=="tray" and not private then connect(v)
    elseif a=="record" then record(v)
    elseif a=="settings" and settings[v] then
        show("idle"); openSettings(v)
    elseif a=="volume" then
        local d=hs.audiodevice.defaultOutputDevice()
        if d and d:volume() then
            d:setVolume(math.max(0,math.min(100,d:volume()+v)))
            quick("sound")
        end
    elseif a=="meetings" then reminders.meetings(v);checkReminders()
    elseif a=="clip" and clips and page=="clipboard" and not private and type(v)=="table" then clipAction(v["do"],v.id)
    elseif a=="emoji" then hs.pasteboard.setContents(v); show("idle")
    elseif a=="activityFocus" and editor and page=="tools" and not private then
        show("idle")
        editor({action="buffer",ws=v.ws,name=v.name},function() end)
    elseif (a=="hintTaken" or a=="hintGone") and habitHints and type(v)=="string" then habitHints.dismiss(v); if usage then usage.action("hint",a=="hintTaken" and "track" or "no") end; refresh()
    elseif a=="suggestDrawn" and suggest then suggest.drawn(v)
    elseif a=="suggest" and suggest and not private and type(v)=="table" then suggest.act(v["do"],v.id)
    elseif a=="journal" and not private then
        if usage then usage.habits(journal,v) end
        journal=v
        if not config.headless then hs.settings.set("pill.journal",v) end
        refresh()
    elseif a=="shelf" and page=="tools" and not private then
        local rows,copied,err=shelf(v.action,tonumber(v.index))
        if copied then ownChange=hs.pasteboard.changeCount() end
        emit("utilityUpdate",{kind="Shelf",items=rows,text=err or (copied and "Copied")})
    elseif (a=="studioArchive" or a=="studioRestore") and page=="tools" and not private and not config.headless then
        local dir=os.getenv("HOME").."/Library/Application Support/Pill"
        local path=dir.."/studio.json"
        if a=="studioArchive" then
            hs.fs.mkdir(dir)
            local temp=path..".tmp"
            local body=hs.json.encode(v)
            if #body>32000000 then hs.alert.show("Board exceeds 32 MB. Save PNGs instead.");return end
            local f=io.open(temp,"wb")
            if not f then hs.alert.show("Cannot create Studio file");return end
            local written=f:write(body)
            local closed=f:close()
            if written and closed and os.rename(temp,path) then hs.alert.show("Saved Studio pages")
            else os.remove(temp);hs.alert.show("Could not save Studio pages") end
        else
            local f=io.open(path,"rb")
            if not f then hs.alert.show("No saved Studio pages");return end
            local pages=hs.json.decode(f:read("*a"));f:close()
            if type(pages)=="table" then emit("restorePages",pages) else hs.alert.show("Unreadable Studio file") end
        end
    elseif a=="studioPaste" and page=="tools" and not private then
        local image=hs.pasteboard.readImage()
        if image then emit("studioImage",image:encodeAsURLString()) else hs.alert.show("Copy an image first") end
    elseif a=="studioExport" and page=="tools" and not private then
        local image=hs.image.imageFromURL(v.image)
        if image and v.save then
            local path=os.getenv("HOME").."/Pictures/Pill-"..hs.host.uuid()..".png"
            if image:saveToFile(path) then hs.alert.show("Saved to Pictures") end
        elseif image and hs.pasteboard.writeObjects(image) then ownChange=hs.pasteboard.changeCount();hs.alert.show("Copied image") end
    elseif a=="textCopy" and not private then textCopy(v)
    elseif (a=="utility" or a=="audioDevice" or a=="brightness" or a=="media") and (page=="tools" or page=="tray") and not private and not config.headless then utility(a,v)
    elseif a=="focusMode" and focus and (page=="home" or page=="tray" or (page=="inbox" and not private)) then
        focus.set(v)
        refresh()
    elseif a=="routeAlert" and not private and page=="inbox" then
        routes[v.app]=v.label
        hs.settings.set("pill.alertRoutes",routes)
        refresh()
    elseif a=="saveAlert" and not private and page=="inbox" then
        local moved=take(alerts,v.ids)
        for i=#moved,1,-1 do
            table.insert(later,1,moved[i])
            if habitHints and moved[i].id=="habits" then habitHints.answered() end
        end
        hs.settings.set("pill.later",later);refresh()
    elseif a=="forgetAlert" and not private and page=="inbox" then
        take(later,v.ids)
        hs.settings.set("pill.later",later);refresh()
    elseif a=="openAlert" and not private and page=="inbox" then
        -- Opening a chat reads all of it.
        local read=take(alerts,v.ids)
        if #read==0 then read=take(later,v.ids);hs.settings.set("pill.later",later) end
        if read[1] then table.insert(alerts,1,read[1]);openAlert(read[1].id,true) end
    elseif a=="dismiss" then
        local waiting=inInbox("habits")
        if type(v)=="table" and v.ids then take(alerts,v.ids)
        else
            local rows=visibleAlerts(type(v)=="table" and v.scope or "All")
            for i=#rows,1,-1 do table.remove(alerts,rows[i].index) end
        end
        if habitHints and not inInbox("habits") and waiting then habitHints.answered() end
        refresh()
    elseif a=="save" then if usage then usage.entries(state,v) end;state=v; hs.settings.set("pill.entries",state); refresh()
    elseif a=="summary" and activity and page=="done" and not private then activity(v)
    elseif a=="summary" and not activity then
        dofile(root.."summary.lua")(config.repos or {},v,jobs,function(result) emit("report",result) end)
    elseif a=="spotlight" then
        show("idle")
        if hs.accessibilityState() then
            hs.eventtap.keyStroke({"cmd"},"space",10000)
        else
            hs.alert.show("Allow Hammerspoon in Accessibility for Spotlight")
        end
    elseif a=="capture" then
        if config.headless then hs.task.new("/usr/sbin/screencapture",nil,{"-ic"}):start()
        else utility("utility","CopyRegion") end
    end
end
port:setCallback(function(m) message(m.body or m) end)
view:html(ui.page(picked.look,'{"platform":"mac"}'))
pill = {findSuggestions=function() if suggest then suggest.find(true) end end,findHabits=function() if habitHints then habitHints.find(true) end end,hang=hang,focus=focus,overlay=overlay,launcher=launcher,view=view, show=show, notify=notify, port=port, jobs=jobs, usage=usage and usage.summary, reminders=reminders, join=function(m) openAlert(m,true) end}
if not config.headless and hs.accessibilityState() and config.desktopBar~=false then
    local html=read("desktopbar.html"):gsub("@tokens",function() return ui.styles("tokens") end)
    bottom=dofile(root.."desktopbar.lua")(html,apps,scanWindows,focusWindow,switchDesktop,function()return private end,editor,workspace,icons,openAccount)
    pill.bottom=bottom
    if surface then bottom.look(surface) end
end
pill.screen=hs.screen.watcher.new(function()
    show(page)
    if bottom then bottom.reset() end
end):start()
if not config.headless then
    if config.hideWhenSharing~=false then pill.share=dofile(root.."share.lua")(hs,sharing) end
    pill.alertWatch=dofile(root.."notifications.lua")(notify)
    local changes=dofile(root.."changes.lua")(hs,function(item)
        if config.changeStrip~=false then overlay.change(item) end
    end,function() return page=="tray" or (page=="home" and picked.open=="original") or page=="tools" end)
    pill.changes=changes
    pill.batteryWatcher=hs.battery.watcher.new(function() updateBattery();changes.power() end):start()
    pill.spaces=hs.spaces.watcher.new(function()
        if bottom then bottom.spaceChanged() end
        if page=="home" or page=="windows" or page=="inbox" or page=="idle" then refresh() end
        focus.place(height)
        changes.space()
    end):start()
end
if not config.headless then
    pill.apps=hs.application.watcher.new(function(_,event,app)
        if event==hs.application.watcher.activated and app and app:bundleID()~=hs.processInfo.bundleID then
            lastApp=app
            if usage then usage.frontmost(app:name()) end
        end
    end):start()
    -- A reload or quit ends the app stay that is open.
    local before=hs.shutdownCallback
    hs.shutdownCallback=function() if recorder then recorder.stop() end if pill.share then pill.share.stop() end if usage then usage.stop() end if before then before() end end
end
pill.toggle=hs.hotkey.bind({"ctrl","alt","cmd"},"P",function() show(page=="idle" and "home" or "idle") end)
pill.launch=hs.hotkey.bind({"ctrl","alt","cmd"},"Space",function() show(page=="launcher" and "idle" or "launcher") end)
local function shortcut(text)
    local mods={}
    for part in text:gmatch("[^+]+") do mods[#mods+1]=part end
    return mods,table.remove(mods)
end
-- Clipboard history on a short key: opens with the search field ready, closes on a second press.
-- Choosing an item copies it and gives the keyboard back to the app you came from, ready to paste.
local function clipboardShortcut()
    if page=="clipboard" then show("idle") return end
    show("clipboard")
    if config.headless then return end
    takeKeyboard()
    jobs.clipboardFocus=hs.timer.doAfter(.15,function()
        if page=="clipboard" then view:evaluateJavaScript("document.querySelector('#search')?.focus()") end
    end)
end
if config.clipboard and config.clipboardKey~=false then
    local mods,key=shortcut(config.clipboardKey or "cmd+shift+v")
    pill.clipboardKey=hs.hotkey.bind(mods,key,clipboardShortcut)
end
-- One key into the meeting that is on or about to start, in the right account.
local function joinNext()
    if usage then usage.action("key","join") end
    local now=os.time()
    local current,coming=reminders.next(now,state)
    if current then joinMeeting(current)
    elseif coming and not private then hs.alert.show("Next meeting to join: "..coming.title.." · "..os.date(coming.start-now>72000 and "%a %H:%M" or "%H:%M",coming.start),3)
    else hs.alert.show("No meeting to join") end
end
if config.taskKey~=false then
    local mods,key=shortcut(config.taskKey or "ctrl+alt+cmd+t")
    pill.taskKey=hs.hotkey.bind(mods,key,function()
        if usage then usage.action("key","tasks") end
        remindTasks(true)
    end)
end
if config.recordKey~=false and not config.headless then
    local mods,key=shortcut(config.recordKey or "ctrl+alt+cmd+r")
    pill.recordKey=hs.hotkey.bind(mods,key,function()
        if usage then usage.action("key","record") end
        if recorder.on() then recorder.stop() else emit("openTool","Capture");show("tools") end
    end)
end
if config.joinKey~=false then
    local mods,key=shortcut(config.joinKey or "ctrl+alt+cmd+j")
    pill.joinKey=hs.hotkey.bind(mods,key,joinNext)
end
local function checkDrawn() end
if not config.headless then
    checkDrawn=dofile(root.."visible.lua")(hs).watch(function()
        local window=view:hswindow()
        return window and window:id()
    end,function() return asleep or not ready or recorder.on() or (hs.caffeinate.sessionProperties() or {}).CGSSessionScreenIsLocked==true end,hs.reload)
    local w=hs.caffeinate.watcher
    pill.wake=w.new(function(event)
        if event==w.screensDidSleep or event==w.systemWillSleep then asleep=true return end
        if event~=w.screensDidWake and event~=w.systemDidWake and event~=w.screensDidUnlock then return end
        asleep=false
        -- Give the lock screen a moment to appear or leave.
        jobs.wake=hs.timer.doAfter(2,function() checkReminders();sync("refresh");checkDrawn() end)
    end):start()
end
local developer=dofile(root.."developer.lua")(notify)
-- An error while Hammerspoon starts, such as a command line call that timed out,
-- can swallow the page's first message. Nothing hides this window on purpose.
local function keepVisible()
    if config.headless or view:loading() then return end
    if not ready then message({action="ready"}) elseif not view:isVisible() then view:show();show(page) end
end
jobs.visible=hs.timer.doAfter(5,keepVisible)
local polling=false
pill.timer=hs.timer.doEvery(30,function()
    keepVisible()
    checkDrawn()
    if habitHints then habitHints.tick() end
    if suggest then suggest.tick() end
    if editor and not private and not polling and hs.application.get("Emacs") then
        polling=true
        editor({action="activity",passive=true},function(snapshot)
            polling=false
            if not private then developer(snapshot) end
        end)
    end
    sync()
    local shelfRows=shelf("refresh")
    if page=="tools" and not private then emit("shelfTick",shelfRows) end
    if focus and (page=="inbox" or page=="home") then emit("focusTick",focus.state()) end
    local day=os.date("%Y-%m-%d")
    if not private and journal.remind and os.date("%H")=="23" and hs.settings.get("pill.financeReminder")~=day then
        local posted=false
        for _,item in ipairs(state) do if item.kind=="finance" and item.date==day then posted=true end end
        if not posted then notify("Nothing noted today","Add what you spent or earned",nil,nil,nil,nil,{kind="finance",page="finance"}) end
        hs.settings.set("pill.financeReminder",day)
    end
    view:evaluateJavaScript("skyTick()")
    checkReminders()
    if page=="idle" then refresh() else updateBattery() end
end)
if config.clipboard then
    -- A named test pasteboard must never stop the main clipboard monitor.
    -- Each instance owns its timer and only reads data when the count changes.
    local previous
    local function checkClipboard()
        local count=hs.pasteboard.changeCount()
        if previous==count then return end
        previous=count
        capture()
    end
    pill.watcher=hs.timer.doEvery(.2,checkClipboard)
end

-- Observe mouse-down without consuming the click destined for the other app.
if hs.accessibilityState() then
    local t=hs.eventtap.event.types
    pill.outside=hs.eventtap.new({t.leftMouseDown,t.rightMouseDown,t.otherMouseDown},function(event)
        if page=="idle" then return false end
        local p=event:location()
        if focus and focus.contains(p) then return false end
        if not inside(p) then
            -- Return immediately so the receiving app never waits for WebKit.
            local current=page
            pill.dismiss=hs.timer.doAfter(0,function()
                -- The clicked app takes the keyboard by itself.
                if page==current then previousApp=nil;show("idle") end
            end)
        end
        return false
    end):start()
end
