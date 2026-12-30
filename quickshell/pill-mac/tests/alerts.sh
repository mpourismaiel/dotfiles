#!/bin/sh
# Live pop-ups and clipboard keys: a meeting and a task card under real clicks, and
# copy, pick and paste with real keys in a temporary TextEdit window.
set -eu
. "$(dirname "$0")/lib.sh"
live 180
h() { hs -c "$1"; }
page() { h 'for i=1,40 do local k,v=debug.getupvalue(pill.show,i);if k=="page" then print(v) end end' | tail -1; }
card() { h "pill.probe=nil;pill.overlay.view:evaluateJavaScript([=[$1]=],function(v,e) pill.probe=v or hs.inspect(e) end)" >/dev/null; sleep .5; h 'print(pill.probe)' | tail -1; }
press() { at=$(card "{const r=alerts.querySelector('$1').getBoundingClientRect();Math.round(r.left+r.width/2)+','+Math.round(r.top+r.height/2)}")
    h "local f=pill.overlay.view:frame();hs.eventtap.leftClick({x=f.x+${at%,*},y=f.y+${at#*,}})"; sleep 1; }
file=$(mktemp /tmp/pill-paste.XXXXXX); mv "$file" "$file.txt"; file=$file.txt
h 'pill.oldMouse=hs.mouse.absolutePosition();pill.oldApp=hs.application.frontmostApplication();pill.oldClip=hs.pasteboard.readAllData();pill.oldEntries=hs.settings.get("pill.entries");pill.show("idle")'
trap 'ending; osascript -e "tell application \"TextEdit\" to close (every document whose name starts with \"pill-paste\") saving no" >/dev/null 2>&1 || true
h "pill.overlay.close();pill.show(\"idle\");hs.pasteboard.writeAllData(pill.oldClip);hs.mouse.absolutePosition(pill.oldMouse);if pill.oldApp then pill.oldApp:activate() end"; rm -f "$file"' EXIT
h 'pill.reminders.meetings({{title="Pill test meeting",start=(os.time()+200)*1000,["end"]=(os.time()+2000)*1000,account="All",link="https://meet.example.com/x"}});pill.timer:fire()'; sleep 1
[ "$(card '[alerts.querySelector(".meeting strong").textContent,alerts.querySelector(".ring b").textContent,alerts.querySelector(".go").textContent].join()')" = "Pill test meeting,4,Join" ]; echo "ok a synced meeting pops up with its minutes and Join"
press .meeting; [ "$(page)" = agenda ]; echo "ok the card opens the agenda"
h 'pill.show("idle")'
h 'pill.notify("2 tasks for today","",nil,"test-tasks",nil,nil,{kind="tasks",key="tasks",page="agenda",stay=20,tasks={{index=1,title="First test task"},{index=2,title="Second"}},due={}})'; sleep .8
press ".task button"; [ "$(card 'String(alerts.querySelectorAll(".task.done").length)')" = 1 ]; echo "ok a circle ticks one task"
press .shut; sleep .3; h 'assert(not pill.overlay.visible())'; echo "ok close button"
if [ "$(h 'print(pill.clipboardKey~=nil)' | tail -1)" = true ]; then
    open -a TextEdit "$file"; sleep 2
    h 'hs.pasteboard.setContents("pill test one")'; sleep .5; h 'hs.pasteboard.setContents("pill test two")'; sleep .5
    h 'hs.eventtap.keyStroke({"cmd","shift"},9,20000)'; sleep 1
    h 'hs.eventtap.keyStroke({"cmd"},19,20000)'; sleep 1
    [ "$(h 'print(hs.pasteboard.getContents())' | tail -1)" = "pill test one" ]; [ "$(page)" = idle ]; echo "ok command 2 copies the second row"
    h 'hs.eventtap.keyStroke({"cmd","shift"},9,20000)'; sleep 1
    h 'hs.eventtap.keyStroke({"alt"},19,20000)'; sleep 1.2
    [ "$(osascript -e 'tell application "TextEdit" to get text of front document')" = "pill test two" ]; echo "ok option 2 pastes into the app you came from"
    h 'hs.eventtap.keyStroke({"cmd","shift"},9,20000)'; sleep 1; h 'hs.eventtap.keyStrokes("pill test")'; sleep .6
    for i in 1 2; do h 'hs.eventtap.keyStroke({"alt"},51,20000)'; sleep .4; done
    h 'hs.eventtap.keyStroke({},53,20000)'; sleep .4; h 'hs.eventtap.keyStroke({},53,20000)'; sleep .6; [ "$(page)" = idle ]; echo "ok option delete and Escape"
fi
echo "PASS live alerts and clipboard keys"
