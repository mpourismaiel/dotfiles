# Web pill tests

`rig.sh` runs one test in a private KWin inside bubblewrap: an empty home, its own D-Bus, no network and no real screen or input. It cannot reach the running desktop. Only the GPU's render node is shared, and `NOGPU=1` leaves that out too.

```sh
OUT=/tmp/pill sh rig.sh test_shell.py              # the real pill: run-pill.sh --web, qs, KWin, PipeWire, Emacs
OUT=/tmp/pill sh rig.sh test_host.py               # the window alone: pointer, keyboard, limits, crashes
OUT=/tmp/pill sh rig.sh test_saves.py              # tasks, meetings and memos stay, however fast they are made
OUT=/tmp/pill sh rig.sh test_launcher.py [satellites]  # favorites, pins and the app menu, with made-up apps
OUT=/tmp/pill sh rig.sh test_windows.py [satellites] [notch] [looks]  # Windows: its size, marks, clicks beside it, keys
OUT=/tmp/pill sh rig.sh test_window_apps.py        # which apps are called open, with made-up apps in the real pill
OUT=/tmp/pill sh rig.sh test_groups.py             # which windows make one app: shared classes, missing ones, icons, two pins with one name
OUT=/tmp/pill sh rig.sh test_satellites.py [notch] # the Satellites bar: picking it, each pill, open gaps, pin, privacy
OUT=/tmp/pill sh rig.sh test_motion.py [film]      # opening, folding, turning back, page to page, less motion
OUT=/tmp/pill sh rig.sh test_notices.py [all]     # Inbox and Later: every button, its edges, hover, press, news and keys
OUT=/tmp/pill sh rig.sh test_notices_native.py     # the same for the native panel behind "Replies and actions"
OUT=/tmp/pill sh rig.sh test_tools.py              # the one Tools page, and Back from the native panes behind it
OUT=/tmp/pill sh rig.sh test_native.py             # the native launcher alone: quick changes to favorites and pins stay
OUT=/tmp/pill OUTPUTS=2 sh rig.sh test_screens.py  # two monitors, and one that goes away
OUT=/tmp/pill sh rig.sh test_bars.py [notch]       # every bar, open and closed, without or with a camera
OUT=/tmp/pill sh rig.sh test_looks.py              # every look, and how long Appearance takes
OUT=/tmp/pill sh rig.sh test_contrast.py [all]     # Windows: can the number and the desktop be read in every state of a row
OUT=/tmp/pill sh rig.sh test_memory.py 200         # memory, idle CPU and frames over many rounds
OUT=/tmp/pill sh rig.sh test_screenshots.py        # ../../screenshots/check.sh, away from the running desktop
```

Pictures and logs land in `OUT`. Use a new folder for each run. `SCALE=1.5` and `SIZE=2880x1800` change the screen. `SIZE=1024x600` shows the bars without words.

`test_shell.py` installs a copy with `copy-pill.sh`, as `deploy.sh` does, and replaces only what needs an account or hardware: the calendar cache, and NetworkManager, BlueZ, UPower and brightness (`fakes.py`). `probe.py` is `webhost.py` with a socket to look into the page. It is only for these tests and is never copied to a config.

Point at a part of the bar, never at a fixed place. The gaps of Satellites move with the width of the clock's digits, so the middle of the screen is a gap for about four hours of the day, and Line is only 5 pixels high. `state()["rects"]` holds the parts that take the pointer now; `middle()` in `test_motion.py` picks one. A check that needs the bar open must also see that it opened. To fix the clock in the page, replace `Date.prototype.toTimeString` as `test_motion.py` does.

The offline tests are in `../test_web.py` and `../test_ids.js`.
