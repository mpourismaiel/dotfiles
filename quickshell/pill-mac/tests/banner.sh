#!/bin/sh
# Live popup checks. Only click when the fixture owns the banner.
set -eu
. "$(dirname "$0")/lib.sh"
live 180
hs -c 'assert(not pill.focus.state().kind and not hs.settings.get("pill.presentation"));pill.testMouse=hs.mouse.absolutePosition();pill.show("home")'
trap 'ending; hs -c "pill.focus.close();pill.show(\"idle\");hs.mouse.absolutePosition(pill.testMouse)"' EXIT
sleep .7
hs -c 'pill.notify("Pill banner check","Testing on-screen delivery","Pill","test-banner-local")'
sleep 1
hs -c 'local screen=hs.screen.primaryScreen();assert(hs.screen.mainScreen():id()==screen:id());local p={x=screen:fullFrame().w/2,y=190};assert(pill.focus.contains(p));pill.clickedPage=nil;hs.eventtap.leftClick(p)'
sleep .8
hs -c 'pill.view:evaluateJavaScript("data.page",function(v)pill.clickedPage=v end)'
sleep .4
hs -c 'print(pill.clickedPage);assert(pill.clickedPage=="inbox");pill.show("idle")'
sleep .7
hs -c 'pill.notify("Pill banner check","Testing on-screen delivery","Pill","test-banner-local")'
sleep 1
hs -c 'assert(pill.focus.contains({x=hs.screen.primaryScreen():fullFrame().w/2,y=70}))'
sleep 7.6
hs -c 'assert(not pill.focus.contains({x=hs.screen.primaryScreen():fullFrame().w/2,y=70}));print("PASS click, collapsed banner and expiry")'
