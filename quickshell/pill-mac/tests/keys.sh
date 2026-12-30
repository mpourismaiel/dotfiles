#!/bin/sh
set -eu
. "$(dirname "$0")/lib.sh"
live 180
name() { emacsclient -s pill -e "(nth $1 pill-names)"; }
hs -c 'pill.prior=hs.application.frontmostApplication()'
emacsclient -s pill -e '(progn (setq pill-test-prev (persp-current-name) pill-test-window (current-window-configuration)) (switch-to-buffer (get-buffer-create "*Pill key probe*")) (evil-insert-state) (select-frame-set-input-focus (selected-frame)))'
trap 'ending; emacsclient -s pill -e "(progn (persp-switch pill-test-prev) (set-window-configuration pill-test-window) (kill-buffer \"*Pill key probe*\"))"; hs -c "pill.prior:activate()"' EXIT
sleep .7
hs -c 'local a=hs.application.get("Emacs");assert(a:isFrontmost());hs.eventtap.keyStroke({"ctrl"},"c",30000,a);hs.eventtap.keyStroke({},"w",30000,a);hs.eventtap.keyStroke({},"2",30000,a)'
sleep .6
emacsclient -s pill -e '(persp-current-name)'|grep -qx "$(name 1)"
hs -c 'local a=hs.application.get("Emacs");assert(a:isFrontmost());for _,k in ipairs({"escape","space","tab","3"})do hs.eventtap.keyStroke({},k,30000,a) end'
sleep .6
emacsclient -s pill -e '(persp-current-name)'|grep -qx "$(name 2)"
hs -c 'local a=hs.application.get("Emacs");assert(a:isFrontmost());for _,k in ipairs({"f6","tab","1"}) do hs.eventtap.keyStroke({},k,30000,a) end'
sleep .6
emacsclient -s pill -e '(persp-current-name)'|grep -qx "$(name 0)"
