#!/bin/sh
# Sends one real macOS notification and one local Pill reminder.
set -eu
. "$(dirname "$0")/lib.sh"
live 180
hs -c 'assert(not hs.settings.get("pill.presentation") and not pill.focus.state().kind and pill.alertWatch:running());pill.sourceRun=hs.host.uuid();pill.focus.close()'
trap 'ending; hs -c "pill.focus.close();pill.show(\"idle\")"' EXIT
hs -c 'pill.show("idle")'
token=$(hs -c 'print(pill.sourceRun)')
osascript -e "display notification \"$token\" with title \"Pill delivery check\""
sleep 2
hs -c 'assert(not pill.focus.contains({x=hs.screen.mainScreen():fullFrame().center.x,y=hs.screen.mainScreen():fullFrame().y+70}));pill.sourceCount=nil;pill.view:evaluateJavaScript("alerts.filter(x=>x.text.includes("..hs.json.encode({pill.sourceRun}).."[0])).length",function(v)pill.sourceCount=v end)'
sleep .5
hs -c 'assert(pill.sourceCount==1,"Expected one inbox copy, got "..tostring(pill.sourceCount));pill.notify("Local reminder",pill.sourceRun,"Pill","check-"..pill.sourceRun)'
sleep .8
hs -c 'assert(pill.focus.contains({x=hs.screen.mainScreen():fullFrame().center.x,y=hs.screen.mainScreen():fullFrame().y+70}));for i=1,32 do local k,a=debug.getupvalue(pill.notify,i);if k=="alerts" then for j=#a,1,-1 do if a[j].text:find(pill.sourceRun,1,true) then table.remove(a,j) end end end end;print("PASS one native inbox copy, no duplicate popup, local banner enabled")'
