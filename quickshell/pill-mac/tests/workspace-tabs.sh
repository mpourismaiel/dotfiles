#!/bin/sh
set -eu
. "$(dirname "$0")/lib.sh"
live 180
hs -c "pill.prev=hs.application.frontmostApplication();pill.testTabs=dofile([[$PWD/hammerspoon/workspace.lua]])(hs,dofile([[$PWD/hammerspoon/local.lua]]),pill.jobs);pill.testTabs.read(function()end)"
sleep 1
hs -c 'local a=pill.testTabs;local counts={};for _,t in ipairs(a.tabs) do counts[t.account]=(counts[t.account] or 0)+1;if t.selected then pill.initialTab=t.id end end;print(hs.inspect(counts));assert(pill.initialTab and counts.Personal)'
trap 'ending; hs -c "pill.testTabs.focus(pill.initialTab)"; sleep 2; hs -c "pill.prev:activate()"' EXIT
hs -c 'for _,t in ipairs(pill.testTabs.tabs) do if t.account=="Personal" and not t.selected and not t.mail then pill.targetTab=t.id;pill.testTabs.focus(t.id);break end end'
sleep 2
hs -c 'for _,t in ipairs(pill.testTabs.tabs)do if t.selected then assert(t.id==pill.targetTab);print("PASS existing Firefox tab");return end end;error("No selection")'
