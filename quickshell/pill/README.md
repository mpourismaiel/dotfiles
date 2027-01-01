# pill — Quickshell top-center overlay

The Orbit + Cove overlay for KDE Plasma 6, KWin and Wayland. Satellites show
time, an upcoming meeting and notification counts flush with the top edge.
Hover or tap for Windows, Clock, Inbox, Later, Tray, and Tools. The pin beside
Tools keeps the full bar visible at rest. Unpin to return to Satellites.
Click the clock for world clocks and Calendar, or right-click for Agenda.
Drag any capsule
to fold the group into a movable clock, or choose **Clock only** in Tray.
Click the small clock to restore the group. Settings → Appearance offers
18, 24 and 28 px resting heights. Ribbon shows up to three system changes
in one strip below the pill. Notifications sit just beneath it. Both move
down as the controls or a panel opens.

**This directory is the source of truth.** The running shell loads a *copy* at
`~/.config/quickshell/pill/`. Edit here (no live effect), test with
`./check.sh` (validation only — python `ast` parse, `bash -n`, headless `qs`
load; touches nothing live), then run `./deploy.sh` to go live (runs check.sh,
then copies only changed files; the live config hot-reloads itself). Never edit
the live config directly. **`deploy.sh` is user-only — AI agents must never run
it, even if instructed; they run `./check.sh` and ask the user to deploy.**

Design rationale ("why is it built this way") lives in `../qs-pill-docs.org` —
one section per file here, plus environment facts (which Wayland protocols KWin
does/doesn't expose, how the pill takes the notification daemon over from
Plasma). Every source file also starts with a header comment saying what it is.

## Windows, Sidecar and Whiteboard

The Windows taskbar keeps pins on the left. Dots indicate running apps and the
accent underline marks the active one. Use the count button at either end of
a group to see extra apps. Click a window title or use its number.

Print Screen opens Sidecar. Select **N** for sequential numbers, **R** to
redraw the region, and **Ctrl+Z** or **Ctrl+Shift+Z** for annotation history.
**Board** or **Ctrl+B** sends the cropped, annotated PNG straight to a new
floating page. Copy and Save also offer **Draw on board** on the notification.

Open **Tools → Whiteboard** or use `qs -p ~/.config/quickshell/pill/init.qml ipc call pill whiteboard`.
Slate has an opaque backing. Trace lets the live desktop show through. The
eye hides or restores an imported image. In Trace, **Capture** takes a new
grab inside the corner marks. Switch between the screen with ink, the bare
screen and transparent ink before copying, saving or creating a new page.

Install `spectacle`, `python-pyqt6` and `wl-clipboard` for these tools.
See [CAPTURE.md](CAPTURE.md) for file locations and keyboard controls.

## The web pill (opt-in)

`run-pill.sh --web` replaces the bar of the first monitor with the shared Pill in
[`../pill-ui`](../pill-ui): Amir Salari's Mac Pill pages, with its bars and themes,
drawn by WebKitGTK. `run-pill.sh` without it is the native pill, as before.

```sh
./run-pill.sh --web          # try it from the repo, or from ~/.config/quickshell/pill
./run-pill.sh                # back to the native bar: quit the pill and start it like this
```

`PILL_UI=web` in the environment does the same, `--native` overrides it. Only a first
argument counts; all others still go to `qs`. It needs `webkit2gtk-4.1`,
`gtk-layer-shell` and `python-gobject`. Without them, or when the page stops three
times within five minutes, the native bar comes back by itself and a card says why.

- **Everything behind it is this pill.** Quickshell still owns the notifications, the
  KWin bridge, the settings and every action. `webhost.py` only draws and reports clicks.
- **Web pages:** home, launcher, windows, clock, agenda, calendar, inbox, later, tray,
  Wi-Fi, Bluetooth, clipboard, Done, weather, memos, devices and Appearance.
- **Satellites**, the loose pills of the native bar: **Tools → Appearance**, the first card
  under your theme. The Bar tab has it too, and can mix it with another bar. It works with
  every theme and keeps its own colours. At rest it shows the next meeting, the time, alerts
  and saved ones, and a shared screen or camera. The gaps let clicks through.
- **Windows** is as large as its contents. A dot under an app says it has a window, a line
  says that window is in use, and a number counts from two. No mark: the app is not open.
  The frame is only the app you are looking at.
- **Tools** is one page with every tool. ‹ Tools leads back to it from each of them, and so
  does Back in a native pane that it opened. The launcher finds the shared tools by name.
- **Native panes, below the web bar:** settings, finance, habits, games, emoji, updates,
  voice, disk, whiteboard, capture, status icons, LAN and VPN, per-app volume, replies.
  Notification cards and Ribbon are native too.
- **Other monitors** keep the native bar. The same `qs ipc call pill …` commands open the
  web page where there is one, and the native pane where there is not.
- **Launcher:** Favorites and All apps, with the favorites and pins of the native launcher.
  Right-click an app, or press the Menu key or Shift+F10, for its own actions, Favorites and
  the taskbar pin. Drag a favorite, or press Alt and an arrow, to move it. Tab changes
  between Favorites and All apps. How often you start an app only orders search results.
- Favorites and pins are in `launcher.json` in the shell's state folder, for both bars.
  Quickshell gives each start path a state folder of its own. A pill that you start from
  the repo has other favorites than the one in `~/.config/quickshell/pill`, and neither
  reads the other's.
- Themes, tasks and memos made on the pages are in `web.json` in the shell's state folder.
  Weather asks Open-Meteo only after you opened it once, and sends only a city.

**Reduce motion** in Settings → Appearance also stills the web pages.

`../tests/web/rig.sh` tests all of this in a private KWin (see `../tests/web/README.md`).

## Habits found in your usage (opt-in)

**Settings → Habit Tracker → Find habits in how I use this computer** keeps a record of
your use and looks for habits worth changing or keeping. It is off until you turn it on,
and it needs the Habit Tracker. It works with the native bar and with `--web`.

- **What it writes:** the name of the app in front and for how many seconds, the pill pages
  and controls you use, and the day a task of the web pages was added, finished, undone or
  removed. Never window titles, messages, links, copied text, task names or amounts.
- **Where:** `usage/usage.jsonl` in the shell's state folder
  (`~/.local/state/quickshell/by-shell/…`), which only your user can open. Nothing is sent
  anywhere. Over 5 MB it goes on in a new file and keeps the old one with its date.
- **When it stops:** at a lock, after five minutes without keys or pointer, and during
  sleep. A call counts while the microphone is on. The pill itself never counts as an app.
- **What it finds:** use after midnight, 90 minutes without a break, a chat app you go back
  to 6 times an hour, your busiest hours, a steady start or end of the day, Agenda in the
  morning, and tasks finished on their day. It looks once a day after 09:00 at the last seven
  finished days. It needs four of them with an hour of use, and a habit must show on two
  thirds of them. A day runs from 06:00 to 06:00.
- **How it tells you:** one card with up to three habits. It waits until you are there:
  unlocked, used in the last minute, no private mode, Do Not Disturb, call, meeting, share,
  recording or fullscreen window. It stays until you open or close it. If the pill stops
  before that, the card returns the next day.
- **Your journal stays yours.** The card opens the Habit Tracker. There **Track** fills in the
  Add habit form, and only **Create habit** writes to `habiq`. ✕ dismisses a habit for good.

Turning it off stops the record at once and keeps the file. Delete the `usage` folder to
start over. `python3 ../pill-ui/usage_report.py 30` prints your last 30 days, and
`--folder <folder>` reads a record somewhere else.

## Changes that fit how you work (web pill only)

With that record on and `--web`, the pill may also suggest a change to itself, one a day at
most: a tool earlier in Tools, a button closer to the middle of the open bar, the view that
Calendar or Done opens with, or a theme or bar for the morning, afternoon or evening. The
rules are in the [Mac guide](../pill-mac/GUIDE.md#changes-that-fit-how-you-work).

- A card asks, with **Try it** and **No**. Nothing changes before Try it. It waits for the
  same moments as the habit card, and the two never come together.
- A click on the card opens **Tools → Appearance → For you**, with a small picture of now and
  after. The card itself has no picture here; on a Mac it does.
- For you lists what you accepted, each with **Undo**, and the switch that turns suggestions
  off. What you refuse or undo is not suggested again.
- Everything is kept in `web.json`, next to your theme. The native bar has an order and a
  calendar of its own and does not change.

## Architecture in one paragraph

`init.qml` is the root: one `PanelWindow` per screen plus all shared state
(settings via `JsonAdapter`, one instance each of the `*State`/bridge-facing QML
components, the KWin DBus plumbing, Ribbon, voice recording, the window
mask). Components receive state via required properties — no singletons.
`Theme.qml` carries every colour/metric/font. Python "bridges" are long-running
`Process`es speaking line-JSON on stdout (winbridge, clipbridge) or one-shot
query tools (orgbridge, gcalbridge, hledgerbridge, voicebridge); each has a QML
state component wrapping it. External control comes through `IpcHandler`
targets (`qs ipc call pill …` — clipboard/emoji/brightness/volume/voice/expand;
`media` for the media keys).

## Files

QML root & chrome:
- `init.qml` — root: windows, all shared state, stage morphing, IPC. Regions are documented per-section in the org file.
- `Theme.qml` — colours, metrics, timings and fonts for Orbit + Cove.
- `OrbitDock.qml`, `OrbitHeader.qml`, `OrbitButton.qml` — the capsules and sheet chrome.
- `OrbitWindows.qml`, `OrbitClock.qml`, `OrbitTray.qml`, `OrbitTools.qml` — the redesigned panels.
- `PillSurface.qml` — edge-attached panel background Shape (convex bottom corners, concave top wings).
- `CollapsedPill.qml` — resting clock + camera/screencast privacy glyphs.
- `OnAirWave.qml` — mic equalizer waveform across the pill while on-air.
- `MSym.qml` — one Material Symbols Rounded glyph.
- `MenuHeader.qml`, `SearchField.qml`, `BusyStripe.qml`, `ConnButton.qml`, `PillToggle.qml`, `PillSlider.qml` — shared menu chrome.
- `MenuKbNav.qml` — generic keyboard navigation over `kbFocusable`-tagged items.

Dashboard:
- `DesktopDots.qml` — virtual-desktop dots (KWin DBus).
- `Taskbar.qml` — pinned + open app tiles, drag-to-reorder.
- `StatusIcons.qml` — network/volume/bluetooth/battery/notification glyph row that opens the menus.

Control-panel menus (opened via `win.menu` index in init.qml):
- `NetState.qml` + `NetworkMenu.qml` — Wi-Fi/wired state and menu.
- `VolumeMenu.qml` — Pipewire devices + per-app streams.
- `BluetoothMenu.qml` — adapter, scan, connect/pair.
- `Brightness.qml` + `BatteryMenu.qml` — per-display brightness (KDE DBus) and power devices.
- `CalendarMenu.qml` (menu 6) — Gregorian and Shamsi month grid, day agenda, calendar events, transactions and forecasts.
- `OrbitClock.qml` and `OrbitDaylight.qml` — local and world clocks with a shared date backdrop for Calendar.
- `EventCard.qml` — event times, meeting status, guests, Join and Open event actions.
- `AgendaMenu.qml` and `AgendaList.qml` — the right-click agenda and the daily list shared with Clock. `AgendaTask.qml` and `AgendaSection.qml` also appear in Calendar.
- `AccountsState.qml` + `AccountsMenu.qml` — calendar account manager (KDE, Google OAuth, Proton ICS); `AccountsMenu` is the Online Accounts page of `SettingsMenu`.
- `SettingsMenu.qml` + `FeaturePage.qml` — the launcher Settings page: sidebar (Online Accounts / Org Agenda / Finance) + per-feature enable toggle & directory field. Org Agenda + Finance ship off; their flags/dirs persist in the launcher settings JSON and gate `OrgAgenda`/`FinanceState`.
- `FinanceState.qml` + `FinanceMenu.qml` (menu 8) — hledger calendar/forecast/register/balances/wishlist, privacy + evening-nag machines.
- `HabitState.qml` + `HabitMenu.qml` (menu 19) + `JungleView.qml` + `treegen.js` + `HabitDots.qml` + `HabitDialog.qml` + `FreezeDialog.qml` + `AddHabitDialog.qml` + `HabitField.qml` + `DateField.qml` + `PillCheckbox.qml` + `habiqbridge.py` — the habit tracker: the `habiq` CLI's plain-text journal rendered as a scrolling per-week jungle (deterministic species trees — oak/willow/pine/acacia/fern & co., curved tapered limbs + multi-tone canopies — one per habit per week; snow on frozen weeks, breeze sway, floor vegetation by weekly score, the whole garden one continuous iso lattice with a centered 5-cell separator row between weeks). Week legend syncs with scroll; right panel = per-habit cards for today; in-pill dialogs log/edit/delete entries (checkboxes for bool habits, a `DateField` masked-input-plus-calendar-popover for dates), manage freezes (one Freeze⇄Unfreeze button tracking the active state) and add/edit habit definitions (`habiq habit add`/`edit`). If the journal dir is a git repo, the header grows a **sync** control (like the finance strip): a status label reporting remote (`N↓`) / local (`N↑` / `N unsaved`) changes plus ONE button that pulls-then-pushes (commit → rebase onto remote → push; a real conflict is aborted untouched and reported, never auto-merged) via `habiqbridge.py`'s `git-status`/`git-sync`. Feature-gated via Settings → Habit Tracker (`settings.habitsEnabled` + journal dir); opened from plant buttons in the calendar/finance headers or the `h` jump.
- `UsageState.qml` + `usagebridge.py` + `usage.js` + `HabitHints.qml` — habits found in your usage (see above). `UsageState` tells the bridge what is in front, whether someone is there and what was pressed. `usagebridge.py` writes the record, runs the finder in `../pill-ui/usage_report.py` and decides when the card comes. `usage.js` is the list of what may be recorded. `HabitHints` is the list above the jungle. Tests: `python3 ../tests/test_usage.py`, `node ../tests/test_usage.js`.
- `suggest.py` — suggestions for the web pill (see above). `webhost.py` runs it, `UsageState` says when someone is there, `WebPill.qml` shows the card. The finder is `../pill-ui/suggestions.py`. Tests: `python3 ../tests/test_suggest.py`.
- `UpdateState.qml` + `UpdatesMenu.qml` (menu 20) + `UpdateLip.qml` + `updatebridge.py` + `updatehelper.py` — system updates. `updatebridge.py watch` checks twice a day without a password (a private fakeroot-synced pacman db, flatpak, AUR via yay/paru, fwupd when present), classifies every package (required = open Arch security advisory, recommended = core system or a week/100 packages behind, optional) and the restart it will need, and holds on unread Arch news. At rest the only signal is `UpdateLip`, a hairline tracing the pill's bottom edge wall to wall (almost transparent = not worth it, faint red = recommended, red + glow = required, gold = hold / restart pending / waiting) that fills as the progress bar during an update; the dashboard gets a leftmost status icon. `UpdatesMenu` is a logbook: checks + runs on the left, the pending list (source toggles, full scrolling package list) / live run (phase rail, log) / past run on the right. Updating runs `pacman -Syu` through `pkexec updatehelper.py` (a root pty relay, the only privileged code) in a detached systemd user unit, so a pill reload cannot kill it; pacman's questions (replace / remove / new key / provider / corrupt file) come back as cards with answer buttons, shown verbatim, never auto-answered except the final "Proceed" your Update click stands for. Every run keeps plain-text logs under `~/.local/state/pill/updates/<stamp>/`. One-shot notification cards (recommended / required / hold / question / finished / failed) go through `Notifications.postLocal`. Offline tests: `../tests/test_updates.py` (scripted fake pacman).
- `KeyboardState.qml` + `KeyboardSettings.qml` (Settings → Keyboard, page 7) + `Kb*.qml` + `aulalayout.js` + `aulabridge.py` — the AULA F75 Max through the AulaF75Driver CLI (`aulactl`, probed in `~/.local/bin` etc.). Tabs: Lighting (19 effects, colour, colourful, brightness/speed 0–5, live rainbow stream), Key colours (paint/drag on a board drawn from the driver's `layout.rs`, read back over USB), Remap (base + Fn layers: key+modifiers with press-to-capture, mouse, media, macro modes, multi-key, disabled, raw), Macros (step strings, or Record), Screen (GIF / image / video → ffmpeg centre-crop 128×128 + frame cap → `aulactl screen`, live packet progress; clock set now + auto-set whenever the board connects), Firmware (Win/Alt+Tab/Alt+F4 locks, Fn hold/toggle, sleep, debounce). The board can't report its config, so drafts + what it last accepted live in `settings.aula`; every write sends a whole section, and Resync re-sends them all. `AULA_DRY=1` makes the bridge print reports instead of sending.
- `DiskState.qml` + `DiskWindow.qml` + `DiskView.qml` (+ `DiskOverview` / `DiskProjects` / `DiskBuckets` / `DiskFiles` / `DiskReview` / `DiskDetail` / `DiskBtn` / `DiskChip` / `DiskSeg`, `diskpages.js`) + `diskbridge.py` + `diskscan.py` + `diskrules.py` — the Disk manager. **A real window, not a pane**: `DiskWindow` is a decorated `FloatingWindow` in a `LazyLoader`, opened by the hard-drive button right of the settings gear or `qs ipc call pill disk` (`diskScan` also rescans); it stays until you close it. `diskscan.py` only reads: one walk of `$HOME` (size of every big folder, videos, games by engine fingerprint), projects (source / dependencies / build output / git per project, git state, last touch, verdict), tool caches (path asked from the tool, then env, then XDG), pacman / AUR / flatpak / journal / Trash, Docker (through the daemon), Steam, thumbnails (orphaned = source file gone), Downloads (duplicates, unpacked archives), hand-installed programs, system folders. Everything removable is an *item* with a risk tier (`free` comes back by itself · `cost` re-download / rebuild · `state` · `data` your files), the reason, how it comes back and the exact command. Ticking only fills the cleanup plan. `DiskReview` is the single place anything is removed: `diskbridge.py verify` re-checks the plan against the disk and returns a token; `apply TOKEN --ack tiers` refuses unless every tier is acknowledged (state / data item by item, large or warned data also by typing the amount), passes every path through `guard()` again, sends your own files to the Trash, hands root commands to a terminal that waits for Enter, and writes a report under `~/.local/state/pill/disk/reports/`. `DiskFiles` is a dired-style browser (j/k, Enter, ^, d flag, x review, y copy path). Names of games / downloads / files are dotted out until "Names hidden" is toggled (`settings.diskDiscreet`). Rule tables (what is a dependency dir, which lockfile restores it, every known cache) live in `diskrules.py` — add a row to teach it an ecosystem. `DEMO=true` serves the invented `diskdemo.json` (regenerate: `../tests/make_diskdemo.py`). Offline tests: `../tests/test_disk.py` (fake `$HOME` in a temp dir).
- `Clipboard.qml` + `ClipboardMenu.qml` — cliphist history + fuzzy search.
- `VoiceMemoMenu.qml` (menu 7), `VoiceRecorderPill.qml`, `VoiceSetup.qml`, `PolishConfig.qml`, `Memos.qml` — voice-memo config, recording face, transcription setup/state.
- `GamesMenu.qml` (menu 11) — the arcade picker, opened from the game-controller button right of the desktop dots; one card per game with its persisted best. Routes to each game's own pane via `playRequested`.
- `TetrisMenu.qml` (9), `BlockBlastMenu.qml` (10), `BrickBreakerMenu.qml` (12), `SnakeMenu.qml` (14), `MinesweeperMenu.qml` (17), `InvadersMenu.qml` (18) — the games: keyboard Tetris, mouse-drag 10×10 block puzzle, paddle-less ballz-style brick breaker, wrap-around Snake, mouse-only Minesweeper, and the Chicken Invaders roguelike mini shooter (autofire ship, egg-dodging, between-wave upgrade drafts). All park-draggable by a header grip; each persists into `settings.<game>`. **Every new game must ship a mock-data stage in `../screenshots/pill/harness.qml` + `../screenshots/check.sh`** — see `../screenshots/README.md`.
- `EmojiMenu.qml` (menu 16) + `emojidata.js` — emoji picker opened from the smiley button (between games and Done) or the `emoji` IPC command; search + category tabs + a keyboard-navigable grid of every emoji, Enter/click copies via `wl-copy`, right-click favourites (`settings.emojiFavorites`). Data bundled in `emojidata.js` (generated from the iamcal emoji-datasource).
- `NotificationHistory.qml` — grouped notification history.

Notifications:
- `Notifications.qml` — the freedesktop notification server + popup/history/DND state.
- `NotificationView.qml` — one card (popup, floating and history variants; inline reply).
- `NotificationStack.qml` — the active-popup deck.
- `ActionBurstPill.qml` — Ribbon, a single strip above notifications for desktop, keyboard, volume, mute and brightness changes.
- `RibbonModel.qml` — holds up to three active readings across screens. Each updates and expires independently.

Launcher & menus that float above the pill:
- `Launcher.qml` — search (KRunner via org.kde.milou) + favourites grid/list + calculator. Regions documented per-section in the org file.
- `ids.js` — edits to the saved favorites and pins, for both launchers and the taskbar. An app that is not installed keeps its place. Test: `node ../tests/test_ids.js`.
- `AppMenu.qml` — floating right-click menu for a DesktopEntry (hosted at `win` level to escape the pill's clip).
- `AppContextMenu.qml` — taskbar app right-click menu (in-pill).
- `TrayMenu.qml` + `TrayMenuLevel.qml` — systray item DBus menus rendered in-pill.
- `PowerConfirm.qml` — full-screen shutdown/reboot/logout confirmation.

The shared web pill (`--web`):
- `WebPill.qml` — starts the host, maps this pill's state to the pages, runs what they ask, gives up when the host does.
- `webhost.py` — the WebKitGTK layer-shell window. JSON lines in and out; no data and no actions of its own.
- `webui.py` — puts the page together from `../pill-ui`, places the bars, and holds the list of messages a page may send.
- `weatherbridge.py` — Open-Meteo forecast and city search.

Python bridges:
- `winbridge.py` — open-window list + active window; loads a KWin script and owns `org.kde.pill` on DBus.
- `clipbridge.py` — cliphist backend.
- `orgbridge.py` — org agenda via emacsclient.
- `gcalbridge.py` — Google/Proton/KDE calendar events (signond SSO); dedups across providers.
- `hledgerbridge.py` — hledger queries for the finance menu.
- `gitbridge.py` — git activity (commits/merges/branches/PRs) for the "Done" work-history page.
- `voicebridge.py` — faster-whisper transcription + optional Claude polish (runs in its own venv).
- `demodata.py` — deterministic fake data for DEMO mode (see below). Not a bridge itself; the five data bridges import it.

Scripts & assets:
- `run-pill.sh` — launcher (resolves Wayland env before Qt starts; `--web` for the web pill).
- `check.sh` — validation only, live-safe (the agent test path).
- `deploy.sh` — check.sh + copy to live config (user-only).
- `copy-pill.sh` — the copying in `deploy.sh` and `install.sh`: this folder, and `../pill-ui` next to it.
- `pill-volume.sh` / `pill-brightness.sh` — media-key helpers bound in KDE Shortcuts (volume goes through pill IPC; brightness via brightnessctl).
- `setup-transcribe.sh` — one-time voice-pipeline setup (venv, shortcuts, API key).
- `source-rnnoise.conf` — PipeWire RNNoise filter-chain used during noise-suppressed recording.
- `transcribe.svg` — notification icon for transcription cards.

## Validating (what check.sh does, and its limits)

`QT_QPA_PLATFORM=offscreen qs -p init.qml` compiles and type-checks every
referenced component. Offscreen there is no Wayland, so a **correct** config
stops with exactly two ERROR lines (`Failed to load configuration` / `No
PanelWindow backend loaded`) — anything else is a real problem. This does NOT
instantiate children inside the PanelWindow delegate, so e.g. a missing required
property there escapes it; for those, use a `Scope`/`FloatingWindow` harness or
the mock-data screenshot rig (`../screenshots/check.sh`, also live-safe — see
the `quickshell-qml-validation` and `quickshell-screenshot-harness` agent
memories). `qmllint` is broken on this
machine; the `qml` tool is useless offscreen — use `qs`.

## DEMO mode (safe screen recording)

Launching the pill with `DEMO=true` in its environment swaps every personal data
source for deterministic fakes, so nothing private (agenda, calendar, finance,
online accounts, project git history, clipboard) is ever read or shown:

```sh
DEMO=true ./run-pill.sh        # or: DEMO=true qs -p init.qml
```

How it works: the five data bridges (`orgbridge`, `gcalbridge`, `hledgerbridge`,
`gitbridge`, `clipbridge`) are spawned by QML `Process`es, which inherit the
launch environment. Each checks `os.environ["DEMO"]` at the top of `main()` and,
when set, hands the whole invocation to `demodata.run(kind, argv)` — so no QML
changes are needed and the real `hledger`/`emacsclient`/`cliphist`/`gh`/Google
paths are never touched.

`demodata.py` generators are **pure functions of the date**: the same calendar
day always yields the same agenda, calendar events and finance transactions; the
clipboard and online accounts are fixed. A finance ledger generated once is the
single source of truth, so balances, register, per-day breakdowns, forecast and
plan all agree. This means a recording can be paused/replayed/re-shot and the
pill looks identical. Pin "today" with `DEMO_DATE=YYYY-MM-DD` for repeatable
shots; test a single command with e.g. `DEMO=1 python demodata.py finance plan EUR`.

Out of scope (may still show real content in DEMO): the taskbar's open windows,
notifications, and launcher search — close/quiet those before recording.
