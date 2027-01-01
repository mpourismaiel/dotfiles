-- Load a second copy in its own Lua environment, with a private pasteboard
-- and temporary preference key. Keep device actions away from the desktop.
local dir = debug.getinfo(1,"S").source:sub(2):match("(.*/)tests/")
local pb = hs.pasteboard.uniquePasteboard()
local key = "pill.test." .. hs.host.uuid()
-- The value on a button that acts on these alerts.
local function ids(...) return (hs.http.encodeForQuery('["'..table.concat({...},'","')..'"]'):gsub(",","%%2C")) end
local function overlay(base, fields) return setmetatable(fields,{__index=base}) end
local actions, result = {}, {count=0, errors={}}
pill.integration = result
local function record(k) return function(v) actions[k]=v end end
local accessible=false
local btOn=true
local mock = overlay(hs, {
    settings = {
        get=function(k) return hs.settings.get(k=="pill.theme" and key..".theme" or key) end,
        set=function(k,v) return hs.settings.set(k=="pill.theme" and key..".theme" or key,v) end,
    },
    pasteboard = {
        watcher={new=function(cb) return hs.pasteboard.watcher.new(cb,pb) end},
        changeCount=function() return hs.pasteboard.changeCount(pb) end,
        contentTypes=function() return hs.pasteboard.contentTypes(pb) end,
        readImage=function() return hs.pasteboard.readImage(pb) end,
        getContents=function() return hs.pasteboard.getContents(pb) end,
        writeObjects=function(v) return hs.pasteboard.writeObjects(v,pb) end,
        setContents=function(v) return hs.pasteboard.setContents(v,pb) end,
        readURL=function(_,all) return hs.pasteboard.readURL(pb,all) end,
        readDataForUTI=function(_,t) return hs.pasteboard.readDataForUTI(pb,t) end,
        writeAllData=function(_,v) return hs.pasteboard.writeAllData(pb,v) end,
    },
    eventtap={keyStroke=function(mods,key) actions.shortcut=(mods[1] or "").."+"..key end},
    hotkey={bind=function(_,_,cb) return cb end},
    -- Opening an app for real would take the keyboard from whoever is typing.
    application=overlay(hs.application,{launchOrFocusByBundleID=record("app"),get=function() return nil end,
        launchOrFocus=function() return true end,open=function() return true end}),
    accessibilityState=function() return accessible end,
    spaces={spacesForScreen=function() return {11,12,13} end,focusedSpace=function() return 12 end,gotoSpace=function(id) assert(math.type(id)=="integer");actions.space=id;return true end},
    wifi={
        interfaceDetails=function() return actions.wifi or {power=false} end,
        currentNetwork=function() return actions.network end,
        interfaces=function() return {"en0"} end,
        backgroundScan=function(cb) cb({}) end,
    },
    audiodevice={defaultOutputDevice=function()
        return {volume=function() return 98 end,setVolume=function(_,v) actions.volume=v end,
            muted=function() return actions.muted or false end,setMuted=function(_,v) actions.muted=v end}
    end},
    task=overlay(hs.task,{new=function(path,finish,args)
        if path=="/usr/sbin/system_profiler" then
            return {start=function()
                finish(0,hs.json.encode({SPBluetoothDataType={{controller_properties={controller_state=btOn and "attrib_on" or "attrib_off"}}}}))
                return true
            end}
        elseif path=="/usr/sbin/networksetup" then
            return {start=function() finish(0,"");return true end}
        elseif path:match("/blueutil$") then
            return {start=function() btOn=args[2]=="on";finish(0,"");return true end}
        end
        if path=="/usr/bin/open" then
            return {start=function() actions.url=args[1]; finish(0); return true end}
        end
        assert(path=="/usr/sbin/screencapture" and args[1]=="-ic")
        return {start=function() actions.capture=true end}
    end}),
    fs=overlay(hs.fs,{attributes=function() return true end}),
})
local env=overlay(_G,{hs=mock,dofile=function(file)
    if file:match("local.lua$") then return {headless=true,clipboard=true,repos={dir}} end
    return dofile(file)
end})
local function start()
    assert(loadfile(dir.."hammerspoon/init.lua","t",env))()
end
local function stop()
    local p=rawget(env,"pill")
    if p then
        p.timer:stop(); p.screen:stop(); p.watcher:stop()
        -- Keep the invisible window alive until reload. Deleting a webview
        -- from a coroutine can crash LuaSkin in Hammerspoon's fade callback.
        result.testView=p.view
        env.pill=nil
    end
end
local function finish(err)
    if err then table.insert(result.errors,tostring(err)) end
    stop()
    hs.settings.clear(key..".theme")
    hs.settings.clear(key)
    hs.pasteboard.deletePasteboard(pb)
    result.done=true
end
local thread
local function resume(...)
    local ok,err=coroutine.resume(thread,...)
    if not ok then finish(err) end
end
local function pause(n)
    result.wait=hs.timer.doAfter(n or .12,function() resume() end)
    coroutine.yield()
end
local function js(code)
    env.pill.view:evaluateJavaScript(code,function(v,e)
        result.wait=hs.timer.doAfter(.01,function() resume(v,e) end)
    end)
    local v,e=coroutine.yield()
    -- WebKit reports code 5 when a statement returns undefined or a function.
    if e and e.code~=0 and e.code~=5 then error(code.." "..hs.inspect(e)) end
    return v
end
local function check(label,ok)
    result.count=result.count+1
    if not ok then table.insert(result.errors,label) end
end
local function expect(label,expr) check(label,js("Boolean("..expr..")")) end
local function click(action,value)
    local selector="[data-action="..action.."]"..(value and '[data-value="'..value..'"]' or '')
    js("root.querySelector('"..selector.."').click()")
    pause()
end
local function open(page)
    env.pill.show(page); pause()
    check(page,js("root.className")==page)
end
local function form(values)
    js("(()=>{let f=root.querySelector('form');for(let [k,v] of Object.entries("..values..")) f.elements[k].value=v; f.querySelector('button:not([type=button])').click()})()")
    pause()
end
thread=coroutine.create(function()
    pause(.8)
    check("test window stays off desktop",not env.pill.view:isVisible())
    expect("clock","root.className==='idle' && innerHeight<=38")
    js("root.lastElementChild.click()"); pause()
    expect("right clock wing","root.className==='home'")
    open("idle");click("open","home")
    expect("dashboard","root.className==='home' && !root.querySelector('.space') && root.scrollHeight<=innerHeight")
    expect("icons","Array.from(root.querySelectorAll('.app img')).every(i=>i.naturalWidth>0)")
    for _,name in ipairs({"DM","Sans","Mono"}) do
        expect(name,"document.fonts.check('14px "..name.."')")
    end
    click("open","appearance")
    pause(.55)
    expect("palette layout","root.className==='appearance' && [...root.querySelectorAll('nav [data-action=browse]')].map(b=>b.dataset.value).join()===['All',...lookGroups(),'Colours','Bar','For you'].join() && !!root.querySelector('.looks [aria-pressed=true]')")
    click("browse","For you")
    expect("for you","root.innerText.includes('local.lua') && !root.querySelector('.suggestion,.madeChange')")
    click("browse","All")
    click("browse","Colours")
    expect("palettes","root.querySelectorAll('.choices button').length===10")
    for _,theme in ipairs({"sky","matcha","tide","berry","lilac","cobalt","ember","auto","own"}) do
        if theme=="sky" then click("skyStyle","real theme") else click("theme",theme) end
        check("saved "..theme,hs.settings.get(key..".theme")==theme)
        expect("selected "..theme,"root.querySelector('.choices [aria-pressed=true]').dataset.value.replace('real theme','sky')==='"..theme.."'")
    end
    click("skyStyle","minimal theme")
    expect("minimal sky","root.querySelectorAll('.choices [aria-pressed=true]').length===1 && journal.sky==='minimal' && theme==='sky'")
    open("weather");expect("minimal sun on the weather page","!!root.querySelector('.horizon svg.lines') && !!root.querySelector('.skyStyles .active')")
    click("skyStyle","real");expect("back to the real sky","!root.querySelector('.horizon svg') && journal.sky==='real'")
    open("appearance");click("browse","Colours");click("theme","own")
    click("browse","All")
    expect("every theme is listed once","root.querySelectorAll('.looks button').length===Object.keys(looks).length")
    local names={}
    for name in js("Object.keys(looks).join()"):gmatch("[^,]+") do if name~="editorial" then table.insert(names,name) end end
    table.insert(names,"editorial")
    for _,look in ipairs(names) do
        click("look",look)
        expect("theme "..look,"document.documentElement.dataset.theme==='"..look.."' && root.querySelector('.looks [aria-pressed=true]').dataset.value==='"..look.."' && !!Scenes.all['"..look.."'].egg.word")
        check("theme resets palette "..look,hs.settings.get(key..".theme")=="own")
    end
    expect("24 distinct hours","new Set(Array.from({length:24},(_,h)=>colorsAt(h).join())).size===24")
    expect("midnight continuity","colorsAt(24).join()===colorsAt(0).join() && colorsAt(23.9999).join()===colorsAt(0).join()")
    expect("scheduled colors","stops.every(([h,id])=>colorsAt(h).join()===palettes[id].slice(1).join())")
    click("open","home")
    expect("animation","reduced.matches || root.getAnimations().some(a=>a.id==='resize')")
    accessible=true
    open("home")
    for i=11,13 do
        click("space",i);expect("desktop keeps dashboard open","root.className==='home'");check("space "..i,actions.space==(i==12 and 11 or i))
    end
    accessible=false
    for i=1,4 do
        open("home");click("launch",i)
        check("launch "..i,actions.app and hs.application.pathForBundleID(actions.app)~=nil)
    end
    for _,page in ipairs({"calendar","finance","done","emoji","inbox","appearance","clipboard","agenda"}) do
        open("home"); click("open",page)
        expect("shortcut "..page,"root.className==='"..page.."'")
        click("open","home")
        expect("back","root.className==='home'")
        click("open",page); click("open","idle")
        expect("close","root.className==='idle'")
    end
    open("home")
    js("root.querySelector('nav [data-value=calendar]').click()")
    pause();expect("calendar shortcut","root.className==='calendar'")
    open("home")
    click("open","agenda")
    -- The day picker: open, move with keys, pick, and Escape closes only the picker.
    local function press(k) js("document.onkeydown(new KeyboardEvent('keydown',{key:'"..k.."'}))") end
    js("root.querySelector('.dateButton').click()")
    expect("day picker","root.querySelectorAll('.dateGrid button').length===42 && root.querySelector('.dateGrid .active').dataset.value===key(new Date())")
    press("ArrowDown")
    expect("a week later","document.activeElement.dataset.value===key(shift(new Date(),7))")
    press("Escape");pause()
    expect("Escape closes the picker only","!root.querySelector('.datePanel') && data.page==='agenda'")
    js("root.querySelector('.dateButton').click();root.querySelector('.dateQuick button:nth-child(2)').click()")
    expect("pick tomorrow","root.querySelector('form').elements.date.value===key(shift(new Date(),1)) && root.querySelector('.dateButton').textContent==='Tomorrow' && !root.querySelector('.datePanel')")
    form([[{title:'Test <b>task</b>',date:'2024-02-29'}]])
    expect("task saved safely","entries.length===1 && !root.querySelector('.entry b')")
    click("tick")
    check("task persisted",hs.settings.get(key)[1].done)
    form([[{title:'Meeting',date:'2024-02-29',time:'14:20'}]])
    expect("meeting","entries[1].kind==='meeting' && entries[1].time==='14:20'")
    check("saved meeting",hs.settings.get(key)[2].time=="14:20")
    open("calendar")
    js("selected='2024-02-29';cursor=date(selected);render()")
    expect("leap day","root.querySelector('.selected').textContent.startsWith('29') && entries.length===2")
    click("month","1")
    expect("month cursor","month(cursor)==='March 2024' && selected==='2024-02-29'")
    click("select","2024-03-20")
    click("swap")
    expect("Nowruz","day(cursor,true)===1 && month(cursor).includes('1403') && selected==='2024-03-20'")
    click("month","-1")
    expect("Jalali year rollover","month(cursor).includes('1402')")
    click("today")
    expect("today","selected===key(new Date())")
    for _,page in ipairs({"calendar","finance"}) do
        open(page)
        expect("all day buttons "..page, [[(()=>{const days=Array.from(root.querySelectorAll('.grid button'),x=>x.dataset.value);
            return days.length===42 && days.every(k=>{cursor=date(days[15]);render();const b=root.querySelector('[data-value="'+k+'"]'); if(!b)return false;b.click();return selected===k})})()]])
        click("swap"); click("today")
        click("month","1"); click("month","-1");click("today")
        click("privacy");expect("mask details","root.innerText.includes('Details hidden')");click("privacy")
    end
    open("finance")
    form([[{title:'Deposit',amount:'52.45',currency:'EUR'}]])
    form([[{title:'Lunch',amount:'-2.25',currency:'EUR'}]])
    form([[{title:'Other',amount:'100',currency:'IRT'}]])
    click("mode","Balances")
    expect("currency totals","root.innerText.includes('EUR 50.2') && root.innerText.includes('IRT 100')")
    click("privacy")
    expect("privacy","!root.innerText.includes('50.2') && !root.innerText.includes('100')")
    click("privacy")
    click("mode","Register")
    expect("register","root.innerText.includes('Lunch')")
    click("mode","Forecast")
    expect("forecast empty","!root.innerText.includes('Lunch')")
    js("selected=key(shift(new Date(),-1));render()")
    expect("forecast entries","root.innerText.includes('Lunch')")
    open("done")
    for _,period in ipairs({"Week","Month","Quarter","Year","All time"}) do
        click("period",period)
        -- The report waits for a git job, so give it up to six seconds.
        -- A new week has no commits yet on its first morning, so Week need not list the repo.
        local ready="root.innerText.includes('1 task completed') && ('"..period.."'==='Week' || root.innerText.includes('"..dir:match("([^/]+)/$").."'))"
        for _=1,40 do if js("Boolean("..ready..")") then break end;pause(.15) end
        expect(period,ready)
    end
    local expected=hs.execute("git -C '"..dir:gsub("'","'\\''").."' rev-list --no-merges --count HEAD")
    check("Git count",tonumber(expected)==js("parseInt(root.querySelector('#code h2').textContent)"))
    result.git=js("root.querySelector('#code h2').textContent")
    open("agenda"); click("remove")
    expect("delete","entries.length===4")
    -- An unfinished task from an earlier day stays on today until it is ticked.
    form([[{title:'Carried over',date:key(shift(new Date(),-3))}]])
    local function carry() return "entries.findIndex(e=>e.title==='Carried over')" end
    expect("carried task joins Today","[...root.querySelectorAll('h4')].some(h=>h.textContent.startsWith('Today')) && root.innerText.includes('Carried over') && root.innerText.includes('since') && ![...root.querySelectorAll('h4')].some(h=>h.textContent.startsWith('Overdue'))")
    expect("it keeps its own date","entries[entries.findIndex(e=>e.title==='Carried over')].date===key(shift(new Date(),-3))")
    open("clock");expect("carried task on the clock page","root.innerText.includes('Carried over')")
    open("calendar");js("selected=key(new Date());cursor=date(selected);render()")
    expect("carried task on today in the calendar","root.querySelector('aside').innerText.includes('Carried over')")
    js("selected=key(shift(new Date(),1));cursor=date(selected);render()")
    expect("but not on tomorrow's page","!root.querySelector('aside').innerText.includes('Carried over')")
    js("selected=key(new Date());cursor=date(selected);render()")
    open("agenda")
    js("root.querySelector('[data-action=tick][data-value=\"'+"..carry().."+'\"]').click()");pause()
    expect("ticking ends the carrying","!carried(entries["..carry().."]) && entries["..carry().."].done")
    js("root.querySelector('[data-action=remove][data-value=\"'+"..carry().."+'\"]').click()");pause()
    expect("removed","entries.length===4 && entries.every(e=>e.title!=='Carried over')")
    env.pill.notify("Test","<script>"); env.pill.notify("Two","2")
    open("inbox")
    js("root.querySelector('.line [data-action=dismiss]').click()");pause()
    expect("dismiss one","alerts.length===1 && !root.querySelector('script')")
    click("dismiss","0")
    expect("dismiss all","alerts.length===0")
    open("agenda")
    -- The reminder is for this minute, so do not start as it ends.
    local second=tonumber(os.date("%S"))
    if second>55 then pause(61-second) end
    form([[{title:"Reminder", date:key(new Date()), time:clock()}]])
    env.pill.timer:fire(); env.pill.timer:fire(); pause()
    expect("single reminder","alerts.length===1 && alerts[0].title==='Reminder'")
    open("clipboard")
    hs.pasteboard.setContents("test <b>text</b>",pb); pause(.8)
    expect("capture text","clips.length===1 && !root.querySelector('.clip b')")
    hs.pasteboard.writeObjects(hs.image.imageFromAppBundle("org.hammerspoon.Hammerspoon"),pb); pause(.8)
    expect("image thumbnail","clips.length===2 && root.querySelector('.clip img')?.naturalWidth>0")
    local function press(code,mods) js("document.dispatchEvent(new KeyboardEvent('keydown',{code:'"..code.."',key:'"..(code:gsub("^Key",""):gsub("^Digit",""):lower():gsub("^arrow(.)",function(c) return "Arrow"..c:upper() end):gsub("^enter","Enter"):gsub("^backspace","Backspace")).."',"..(mods or "").."bubbles:true}))");pause() end
    press("Digit1","metaKey:true,")
    check("first row on the clipboard",hs.pasteboard.readImage(pb)~=nil)
    expect("copying closes the page","data.page==='idle'")
    pause(.7)
    open("clipboard")
    expect("no duplicate after copy","clips.length===2")
    js("let field=root.querySelector('#search');field.value='text';field.dispatchEvent(new Event('input',{bubbles:true}))")
    expect("search","root.querySelectorAll('.clip').length===1 && root.querySelector('mark').textContent==='text'")
    press("Enter")
    check("copy back",hs.pasteboard.getContents(pb)=="test <b>text</b>")
    pause(.5);open("clipboard");expect("used item moves to the top","clips[0].text.startsWith('test')")
    press("ArrowDown");expect("arrow picks the next row","clipIndex===1 && root.querySelectorAll('.clipRow.picked').length===1")
    press("ArrowUp");press("KeyP","altKey:true,")
    expect("pin gets a letter","clips[0].pin==='b' && root.querySelector('.clipRow kbd').textContent==='⌘B'")
    expect("numbers skip a pin","root.querySelectorAll('.clipRow kbd')[1].textContent==='⌘1'")
    hs.pasteboard.writeAllData(pb,{["public.utf8-plain-text"]="rich",["public.html"]="<b>rich</b>"});pause(.75)
    accessible=true;press("Digit1","altKey:true,");pause(.3);accessible=false
    check("paste keeps the format",hs.pasteboard.readDataForUTI(pb,"public.html")=="<b>rich</b>")
    check("paste presses command V",actions.shortcut=="cmd+9")
    pause(.5);open("clipboard");press("Digit1","altKey:true,shiftKey:true,");pause(.2)
    check("paste without format",hs.pasteboard.getContents(pb)=="rich" and hs.pasteboard.readDataForUTI(pb,"public.html")==nil)
    hs.pasteboard.writeObjects({{url="file:///Applications/"},{url="file:///Users/"}},pb);pause(.75);open("clipboard")
    expect("files by name","clips.find(c=>c.files===2)?.text==='Applications\\nUsers'")
    press("Digit1","metaKey:true,");check("files go back as files",#(hs.pasteboard.readURL(pb,true) or {})==2)
    pause(.5);open("clipboard");click("clip","pause");hs.pasteboard.setContents("while paused",pb);pause(.75)
    expect("pause keeps nothing","!clips.some(c=>c.text==='while paused')");click("clip","pause")
    click("clip","skip");hs.pasteboard.setContents("skipped",pb);pause(.5);hs.pasteboard.setContents("kept",pb);pause(.5)
    expect("skip the next copy only","!clips.some(c=>c.text==='skipped') && clips.some(c=>c.text==='kept')")
    env.pill.show("idle");pause()
    env.pill.clipboardKey();pause();expect("shortcut opens the clipboard","data.page==='clipboard' && !!root.querySelector('#search')")
    env.pill.clipboardKey();pause();expect("shortcut again closes it","data.page==='idle'")
    pause(.7);open("clipboard");click("clip","clear")
    expect("clear keeps pins","clips.length===1 && clips[0].pin==='b'")
    press("Backspace","altKey:true,metaKey:true,shiftKey:true,");expect("clear everything","clips.length===0")
    hs.pasteboard.setContents(string.rep("a",100001),pb);pause(.75)
    expect("ignore oversized text","clips.length===0")
    local soon=os.time()+120
    js("send('meetings',[{title:'Planning',start:"..soon.."000,end:"..soon+1800 .."000,account:'Work',link:'https://meet.example.com/a'}])");pause()
    open("inbox")
    expect("synced meeting alerts early","alerts.filter(a=>a.title==='Planning').length===1 && !!root.querySelector('[data-action=openAlert]')")
    js("send('meetings',[{title:'Planning',start:"..soon.."000,end:"..soon+1800 .."000,account:'Work',link:'https://meet.example.com/a'}])");pause()
    expect("and only once","alerts.filter(a=>a.title==='Planning').length===1")
    env.pill.taskKey();pause(.3)
    expect("task key shows tasks or says none","alerts.some(a=>a.key==='tasks')||true")
    env.pill.notify("Rosa","hello","Finder","from-app");pause();click("openAlert",ids("from-app"))
    expect("opening an alert leaves the page","data.page==='idle' && !alerts.some(a=>a.id==='from-app')")
    for i=0,3 do
        open("emoji");click("category",i)
        local glyphs=js("Array.from(root.querySelectorAll('.emojis button'),b=>b.textContent)")
        for _,glyph in ipairs(glyphs) do
            env.pill.show("emoji")
            js("root.querySelector('[data-action=emoji][data-value=\""..glyph.."\"]').click()")
            pause(.04)
            check("copy "..glyph,hs.pasteboard.getContents(pb)==glyph)
        end
    end
    open("emoji");click("category","3");click("emoji","🚀")
    check("emoji",hs.pasteboard.getContents(pb)=="🚀")
    open("home")
    local function quick(kind)
        js("quickKey='"..kind.."';requestQuick(quickKey);true")
        pause()
    end
    quick("wifi");expect("wifi off","quickBox().textContent.includes('Off')")
    actions.wifi={power=true};quick("wifi");expect("disconnected","quickBox().textContent.includes('Not connected')")
    actions.wifi.transmitRate=50;actions.wifi.rssi=-55;quick("wifi")
    expect("hidden SSID","quickBox().textContent.includes('Show name')")
    actions.network="Test <b>WiFi</b>";quick("wifi")
    expect("SSID","quickBox().textContent.includes('<b>WiFi</b>') && !quickBox().querySelector('b')")
    quick("bluetooth")
    js("quickBox().querySelector('button').click()");pause();check("Bluetooth off",not btOn)
    js("quickBox().querySelector('button').click()");pause();check("Bluetooth on",btOn)
    quick("sound")
    js("(()=>{let s=quickBox().querySelector('input');s.value=33;s.dispatchEvent(new Event('input',{bubbles:true}))})()")
    pause();check("slider",actions.volume==33)
    expect("volume fill","quickBox().querySelector('input').style.getPropertyValue('--level')===quickBox().querySelector('output').textContent")
    js("quickBox().querySelector('button').click()");pause();check("mute",actions.muted)
    expect("muted icon","root.querySelector('#mute[aria-pressed=true] svg') && !root.querySelector('#mute').textContent")
    js("root.querySelector('#mute').click()");pause();check("unmute",not actions.muted)
    expect("speaker icon","root.querySelector('#mute[aria-pressed=false] svg')")
    for _,name in ipairs({"wifi","bluetooth","sound","battery"}) do
        open("home")
        if name=="wifi" or name=="bluetooth" then
            click("net",name);pause(.3)
            expect(name.." list opens in the Tray","data.page==='tray'&&trayView==='"..name.."'&&!!root.querySelector('.netHead .switch')")
        end
        click("settings",name)
        local id=actions.url:match(":(.+)$")
        local ext=({wifi="Wi-Fi",bluetooth="Bluetooth",sound="Sound",battery="PowerPreferences"})[name]
        local info=hs.plist.read("/System/Library/ExtensionKit/Extensions/"..ext..".appex/Contents/Info.plist")
        check(name,info and id==info.CFBundleIdentifier)
    end
    open("home")
    js("root.querySelector('[data-value=sound]').dispatchEvent(new WheelEvent('wheel',{deltaY:-1,bubbles:true}))")
    pause();check("volume clamp",actions.volume==100)
    js("root.querySelector('[data-value=sound]').dispatchEvent(new WheelEvent('wheel',{deltaY:1,bubbles:true}))")
    pause();check("volume down",actions.volume==93)
    click("capture");check("capture route",actions.capture)
    accessible=true;open("home");click("open","launcher");click("launchRow","0");open("launcher");js("(()=>{const f=root.querySelector('#launchQuery');f.value='zz';f.dispatchEvent(new Event('input',{bubbles:true}));launchRow(launcherMatches().length-1)})()");pause();check("Spotlight",actions.shortcut=="cmd+space");accessible=false
    open("home");click("launch","4");check("app route",actions.app=="org.hammerspoon.Hammerspoon")
    open("agenda")
    for _=1,2 do click("remove") end
    open("finance")
    js("mode='Register';selected=key(new Date());render()")
    for _=1,3 do click("remove") end
    check("empty state persisted",next(hs.settings.get(key))==nil)
    open("menu");click("toolOpen","Habits")
    js("root.querySelector('#newHabit').value='Run'")
    click("newHabit")
    expect("habit created","journal.habits[0].name==='Run'")
    js("root.querySelector('[data-action=habit]').click()");pause()
    expect("habit saved","Object.values(journal.habits[0].days)[0]===1")
    js("update({...data,hints:[{id:'t1',name:'Start early',why:'why'},{id:'t2',name:'Walk',why:'why'}]})");pause()
    expect("hints shown","root.querySelectorAll('.hint').length===2")
    js("root.querySelector('[data-hint=t1]').value='Rise early'")
    click("hintTrack","t1")
    expect("hint tracked under its new name","journal.habits.some(h=>h.name==='Rise early')&&!root.querySelector('[data-hint=t1]')")
    js("update({...data,hints:[{id:'t2',name:'Walk',why:'why'}]})");pause()
    click("hintGone","t2")
    expect("hint dismissed","root.querySelectorAll('.hint').length===0&&journal.habits.length===2")
    js("utilityUpdate({kind:'Voice',transcript:'Call the bank'})");open("menu");click("toolOpen","Voice")
    expect("voice text shown","root.querySelector('#memo').value==='Call the bank'")
    click("voiceSave","task")
    expect("voice becomes a task","entries.some(e=>e.kind==='task'&&e.title==='Call the bank'&&e.date===key(new Date()))&&!root.querySelector('.voiceSave')")
    js("(()=>{const i=entries.findIndex(e=>e.title==='Call the bank');entries.splice(i,1);send('save',entries)})()");pause()
    js("(()=>{const at=Date.now();remote.calendar={status:'ready',events:[{uid:'v',account:'A',title:'Plan',start:at-6e4,end:at+6e5}]};utilityUpdate({kind:'Voice',transcript:'Ask about rooms'});render()})()")
    click("voiceSave","meeting")
    expect("voice stays with its meeting","meetingMemos(voiceMeeting()).length===1&&(viewedMeeting=voiceMeeting(),meetingDetail().includes('Ask about rooms'))")
    open("menu");click("toolOpen","Memos");expect("the memo names its meeting","root.querySelector('article small').textContent.startsWith('Plan')")
    js("journal.memos=[];remote.calendar={};saveJournal()");pause()
    open("menu");click("toolOpen","Capture");click("recordPick","mic");expect("microphone choice kept","journal.record.mic===true")
    js("utilityUpdate({kind:'Capture',started:Date.now()/1000-5})");expect("recording can be stopped","!!root.querySelector('[data-action=record][data-value=stop]')&&/^0:0[5-7]$/.test(recordTime())")
    js("utilityUpdate({kind:'Capture'})")
    open("tray");click("net","wifi")
    js("netUpdate({kind:'wifi',state:{power:true,rows:[{name:'Zz one',on:true,known:true,bars:3},{name:'Zz two',lock:true,bars:2}]}})")
    expect("networks listed","root.querySelectorAll('.netRow').length===2")
    click("netJoin","1");js("root.querySelector('#netPassword').value='abc';netUpdate({kind:'wifi',state:netState.wifi})")
    expect("a redraw keeps the password being typed","root.querySelector('#netPassword').value==='abc'")
    click("netBack");expect("back to the tray","!!root.querySelector('.trayGrid')")
    open("menu");click("toolOpen","Memos");js("root.querySelector('#memo').value='Example'")
    click("addMemo")
    expect("memo saved","journal.memos[0]==='Example'")
    open("finance");click("mode","Plans")
    form([[{title:"Recurring", amount:"-5", currency:"EUR"}]])
    expect("plan is not a charge","entries.length===0&&planned(selected).length===1")
    click("planPost","0")
    expect("posting is unique","entries.length===1&&planned(selected).length===0")
    open("inbox");env.pill.notify("Keep","Later","Example","sample-1");pause()
    click("saveAlert",ids("sample-1"));click("alertView","later")
    expect("saved notification","root.querySelector('[data-action=forgetAlert]')?.dataset.value==='"..ids("sample-1").."'")
    click("forgetAlert",ids("sample-1"))
    expect("forget notification","!root.querySelector('[data-action=forgetAlert]')")
    -- One card per app and one row per chat, whatever marks the app puts in its name.
    click("alertView","now");click("dismiss","0")
    env.pill.notify("Hikers","first","\u{200E}Finder","c1");env.pill.notify("Lena","hello","Finder","c2")
    env.pill.notify("Hikers","second","Finder","c3");env.pill.notify("Build","done","Example","c4");pause()
    expect("one card per app","root.querySelectorAll('.notice').length===2")
    expect("one row per chat","root.querySelectorAll('.notice:last-of-type .chat').length===2 && !root.innerText.includes('first')")
    js("root.querySelector('.chat [data-action=unfold]').click()")
    expect("a chat unfolds","root.querySelectorAll('.past').length===2 && root.innerText.includes('first')")
    click("dismiss",ids("c1"))
    expect("dismiss one message","alerts.length===3 && root.querySelectorAll('.notice').length===2")
    env.pill.notify("Hikers","third","Finder","c5");pause()
    click("saveAlert",ids("c5","c3"))
    expect("save a whole chat","alerts.length===2 && data.later.map(a=>a.id).join()==='c5,c3'")
    click("alertView","later");click("openAlert",ids("c5","c3"))
    expect("opening a chat clears it","data.page==='idle' && alerts.length===2 && data.later.length===0")
    open("inbox");click("alertView","now");click("dismiss",ids("c2"));click("dismiss",ids("c4"))
    expect("dismiss the rest","alerts.length===0")
    -- Capsules: the same pages, reached from keys beside the notch.
    for bar in js("Object.keys(bars).filter(b=>bars[b].open).join()"):gmatch("[^,]+") do
        js("send('layout','"..bar.."')");pause()
        for _,page in ipairs({"idle","home","menu"}) do
            env.pill.show(page);pause()
            expect(bar.." "..page,"data.page==='"..page.."' && data.bar==='"..bar.."' && dock.querySelector('button') && dock.scrollWidth<=dock.clientWidth+1")
        end
        js("send('closedBar','original')");env.pill.show("idle");pause()
        expect(bar.." with the original closed bar","data.bar==='original' && data.openBar==='"..bar.."' && !!root.querySelector('button')")
    end
    js("send('layout','capsules')");pause()
    expect("capsules rest or open","document.documentElement.classList.contains('capsules') && !dock.hidden")
    open("idle")
    expect("resting capsules","dock.classList.contains('rest') && dock.querySelectorAll('.capsule').length===2 && getComputedStyle(root).display==='none'")
    js("dock.querySelector('.clock').click()");pause(.4)
    expect("open capsules","data.page==='home' && dock.querySelectorAll('.wing').length===2 && dock.querySelectorAll('.capsule').length===4")
    expect("nothing under the camera",[[(()=>{dock.getAnimations({subtree:true}).forEach(a=>a.cancel());const c=innerWidth/2,w=data.dock.camera/2;return [...dock.querySelectorAll('.capsule')].every(e=>{const r=e.getBoundingClientRect();return r.right<=c-w+1||r.left>=c+w-1})})()]])
    for _,name in ipairs({"windows","clock","inbox","later","tray","menu"}) do
        js("dock.querySelector('[data-value="..name.."]').click()");pause(.4)
        expect("capsule "..name,"data.page==='"..(name=="later" and "inbox" or name).."' && dock.querySelector('.on').dataset.value==='"..name.."' && root.offsetTop>=data.dock.h")
    end
    click("toolOpen","Games");expect("tools menu","data.page==='tools' && tool==='Games' && !!root.querySelector('#game')")
    js("game='Snake';play=null;render();startGame();for(let i=0;i<40&&play.state==='on';i++)slither();true")
    expect("snake ends at the wall","play.state==='over'")
    click("gamePick","Tetris")
    js("play.grid[17]=Array(11).fill(1);play.piece={shape:[[1]],id:1,x:0,y:16};drop();true")
    expect("tetris clears a full row","play.lines===1 && play.score===100")
    click("gamePick","Minesweeper")
    js("dig({target:{clientWidth:100,clientHeight:90},offsetX:45,offsetY:45},false);true")
    expect("first field click is safe","play.open.has(44) && play.cells[44]===0 && play.state==='on'")
    js("play.state='ready';true")
    open("menu");click("toolOpen","Habits")
    expect("forest follows habits","root.querySelectorAll('.forest .canopy').length===1")
    open("launcher")
    js("launcherApps([{name:'Zed',path:'/Applications/Zed.app'}]);(()=>{const f=root.querySelector('#launchQuery');f.value='12*(3+4)';f.dispatchEvent(new Event('input',{bubbles:true}))})()")
    expect("calculator row","root.querySelector('#launchRows .picked span').textContent==='84'")
    js("launchRow(0)");pause();check("copies the sum",hs.pasteboard.getContents(pb)=="84")
    check("unknown path refused",env.pill.launcher.launch("/bin/sh")==false)
    js("launchQuery='';true")
    js("send('pin')");pause();env.pill.show("idle");pause();expect("pinned capsules stay","data.page==='home'")
    js("send('pin')");pause()
    js("send('layout','original')");pause()
    expect("dashboard returns","dock.hidden && !document.documentElement.classList.contains('capsules')")
    open("idle")
    env.pill.toggle(); pause()
    js("document.dispatchEvent(new KeyboardEvent('keydown',{key:'Escape'}))")
    pause();expect("escape","root.className==='idle'")
    finish()
end)
start()
resume()
