# Tests

| Command | Needs | Use |
| --- | --- | --- |
| `sh tests/static.sh` | Node, Python 3, `lua@5.4` | After any change. |
| `sh tests/layout.sh` | Node, Chrome | After any change to a page, theme or style. Under a minute. Checks overflow and the habit card, then contrast |
| `sh tests/check.sh` | The Pill running | Before a commit. Runs both of the above first |
| `sh tests/integration.sh` | The Pill running | Before a commit. A hidden copy with temporary data |
| `sh tests/seen.sh` | The Pill running, Mac unlocked | After a reload or restart. Fails when the Pill's window is missing from the screen or blank. Only looks, so it does not wait for a free Mac |
| Live tests below | Unlocked Mac, hands off | When you changed what they cover |

`sh tests/layout.sh shot out.png "look=watch&page=tray" "look=robot&page=clock"` draws pages with sample data. `high=32` draws the bar for a lower menu bar, `battery=10` and `alerts=0` set what it shows, and `SCALE=2` before the command gives sharper pictures. `bar=island` picks a bar and `play=0.5` in a query freezes that theme's show halfway.

`sh tests/layout.sh contrast` runs only the contrast part (`layout/contrast.js`), in about ten seconds. It draws the ten object themes on the open bar, Tray, Inbox and Agenda, by day and in the evening, and fails when a label has less than 4.5:1 against the material behind it. It prints the lowest label of each theme. Away from a Mac it uses Chrome's software WebGL and takes a minute or more. Without any WebGL it prints `SKIPPED` and checks nothing. Keys filled with a gradient are not measured.

Every script that calls `hs` sources `tests/lib.sh`, which closes its input and gives it a time limit. `static.sh` enforces that, and also that each file here is listed below.

Live tests and `check.sh` call `live <seconds>` from the same file. It waits until the mouse and keyboard have rested for ten seconds, shows a card in the Pill saying a test is coming and how long it may take, and starts four seconds later. Moving the mouse, clicking, scrolling or typing stops the test at once, and what it changed is put back. A test that passes its time limit stops the same way. Exit code 75 means someone is using the Mac (it stayed in use for five minutes, or they came back), 124 means the limit. `PILL_NOW=1` skips only the wait.

`live.lua` tells you from the test by the process that made each event, so a test must post its clicks and keys through `hs`. The trap that restores things starts with `ending`, so coming back late cannot cut the restore short. `static.sh` enforces that.

## Run by the commands above

- `static.sh`: `bundle.js` (scripts join into one page), `untrusted.js` (names from other people stay text on every page, and Linux pages never speak of a Mac; `page.js` opens the page for it), `suggest.js` (what an accepted suggestion does to Tools, the bars and the pages, also when a button is gone or new), `sky.js`, `launcher.js`, `agenda.js`, `links.js`, `reminders.lua`, `habits.lua` (the habit card waits until you are at the Mac, stays, and comes back once a day until answered), `suggest.lua` (the suggestion card, Try it, No, Undo, off, and a theme for part of the day), `connect.lua` (Wi-Fi and Bluetooth lists with pretend devices), `visible.lua` (a blank window restarts the Pill once), `geometry.lua` (`ui.lua` against the sums the Linux Pill is held to, and the whole page; `json.lua` reads JSON for it), `bars.lua` (which bars a theme, a layout or a hand-picked bar leaves you with), `usage.lua` (app time, idle, habits and tasks without titles), `activity.py`, `usage_report.py` (the finder in `../pill-ui`: the usage day, and each habit just above and just below its limit), `suggestions.py` (the same for each suggestion, with ties, busy days and refused ones), `yield.sh` (a live test stops for you, with a pretend `hs`), `install.sh` (into a temporary home)
- `check.sh`: `smoke.lua`, `clips.lua`, `windows.lua`, `accounts.lua`, `focus.lua`, `shelf.lua`, `utilities.lua`, `webmail.lua`
- `integration.sh`: `integration.lua`
- Shared: `lib.sh`, `live.lua`, `README.md`

## Live tests

These move the pointer or open pages, then restore them. One marked D needs `sh tests/dashboard.sh tests/<name>.sh`, which switches to the Original bar and back.

| File | Covers |
| --- | --- |
| `capsules.sh` | Hover, click, outside click, change strip, alerts, launcher keys, focus return |
| `alerts.sh` | Meeting and task cards under real clicks, clipboard keys, pasting into another app |
| `bars.sh` | Every open and closed bar: size, hover, folding, a page below, the camera, and one theme switch. The switching rules are in `bars.lua` |
| `themes.sh` | Every theme and its show in the real Pill, frame cost, and stillness at rest |
| `quick.sh` D, `sound.sh` D, `sliders.sh` | Quick controls, volume, every slider |
| `live-dashboard.sh` D, `battery.sh` D, `focus-bar.sh` D, `center.sh` D | Dashboard artwork, battery gauge, Focus bar, opening alignment |
| `open.sh` D, `settings.sh` D, `spaces.sh` D | Clicks around the camera, System Settings, desktop switching |
| `desktop.sh` | The toggle shortcut and geometry |
| `desktopbar.sh`, `desktop-accounts.sh` | The deck: handle, desktops, contents and account data |
| `banner.sh` D, `notification-source.sh`, `live-focus.sh` | Alerts, macOS notifications, Focus |
| `tools.sh`, `reports.sh` | Tools pages, Done report filters |
| `routes.sh`, `workspace-tabs.sh` | Firefox containers and tabs |
| `privacy.lua`, `routing.lua` | Presentation privacy, alert routing on the running copy |
| `keys.sh`, `perspectives.sh`, `workspace-live.sh` | The Emacs profile |
| `editor.el`, `workspace.el` | Emacs, isolated: `emacs -Q --batch -l tests/editor.el` |
