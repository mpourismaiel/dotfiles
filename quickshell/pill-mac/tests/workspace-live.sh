#!/bin/sh
set -eu
. "$(dirname "$0")/lib.sh"
live 180
emacsclient -s pill -e '(progn
  (cl-assert (equal (seq-take (mp/workspace-names) (length pill-names)) pill-names))
  (cl-assert (eq (lookup-key evil-normal-state-map (kbd "SPC TAB 1")) (quote mp/workspace-switch-to-0)))
  (cl-assert (eq (lookup-key evil-normal-state-map (kbd "SPC SPC")) (quote mp/super-menu)))
  (cl-assert (buffer-live-p (mp/dashboard-buffer)))
  (unless (mp/workspace-hud-visible-p)
    (unwind-protect
        (progn (mp/workspace-hud-open) (cl-assert (frame-live-p mp/workspace-hud--frame)))
      (mp/workspace-hud-close)))
  (cl-assert (equal (seq-take (mp/workspace-names) (length pill-names)) pill-names))
  (mp/workspace-save-session)
  (cl-assert (file-exists-p persp-state-default-file))
  "PASS workspace dashboard, HUD, commands and persistence")'
