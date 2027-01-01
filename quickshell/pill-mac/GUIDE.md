# Mac Pill guide

Every page, setting and option. For what it is and the short way to install it, see [README.md](README.md).

**Contents** · [Install](#install) · [Bars](#bars) · [Themes](#themes) · [Launcher](#launcher) · [Menu bar](#menu-bar) · [Connect accounts](#mail-and-calendar-accounts) · [Quick controls](#quick-controls) · [Troubleshooting](#troubleshooting) · [Remove](#remove)

`./install.sh` installs the Pill only. It leaves the Dock, browser, shell and system settings alone. The default installation works without accounts or clipboard history. Weather contacts Open-Meteo in every theme.

## Install

Follow [README.md](README.md#install), or give [INSTALL.md](INSTALL.md) to your agent. Run the commands on this page from `quickshell/pill-mac` in the checkout.

For automatic startup, enable **Launch Hammerspoon at login** in Hammerspoon settings. For Space switching, allow Hammerspoon in **System Settings → Privacy & Security → Accessibility**. Each dot represents a desktop or full-screen app on the primary display. The filled dot marks the active Space. Click a dot to switch through Mission Control. The dashboard stays open so you can switch again. The dots stay hidden without permission.

**First check** — Press Control + Option + Command + P. The capsules open beside the camera. Click the clock to see your day, and press the shortcut again to collapse. Test this before hiding any system controls.

## Bars

A **bar** is the shape of the Pill around the notch. Pick one in **Tools → Appearance → Bar**. Any bar works with any theme. A tap sets the open and the closed form together. **Mix two bars** sets them apart, so you can rest as one bar and open as another.

| Bar | Closed | Open | Top space |
| --- | --- | --- | --- |
| Original | One wide bar with the time and the next thing | The dashboard: app icons, desktop dots and quick controls | Both sides, one panel |
| Capsules (default) | Two capsules | Separate keys on both sides | Both sides |
| Satellites | Loose pills: the next meeting, the time, alerts and saved ones | Three pills: paper, dark, paper. The same colours in every theme | Both sides |
| Island | Hugs the notch | Grows down as one shape, and the page grows out of it | Close to the notch |
| Line | A thin line: your day on the left, alerts or the next meeting on the right | A strip from edge to edge with your next meeting | Almost none when closed |
| One side | One capsule on the right | Everything to the right | The menus on the left stay free |
| Beads | The time, and one bead for each alert | Round icons that swell under the pointer and show their name | Small |
| Fan | A tab under the notch | Keys in a half circle | Both sides stay free |

Ten more are **objects**: one thing that goes into the notch on the left and comes out on the right. Closed, the time and the note are on it. Open, it is the same thing made longer, with every key on it.

| Object | What it shows |
| --- | --- |
| Dragonslayer | A slab of raw iron through the notch. Blood runs further along it as a meeting gets close. |
| Lightsaber | The blade is your battery. It turns red under 20%. |
| Formula 1 | The rear light blinks and the brakes glow before a meeting. |
| Koobideh | One grilled tomato for each alert, up to three. |
| Spider-Verse | Hangs from the notch by a thread and swings when an alert lands. |
| Venom | The notch is alive. Its eyes turn red for alerts and close in private. |
| Gargantua | Light bends round the notch and burns brighter before a meeting. |
| Kamehameha | A beam goes into the notch and comes out bigger. It grows before a meeting. |
| Raiden | The notch is the sheath. More lightning for more alerts. |
| Nichirin | A black blade in water. After five in the evening the water becomes flame. |

Blood drops, Spider-Verse, Venom and Gargantua hang a little under the menu bar. Clicks go through that part to the app below.

Point at a closed bar to open it. Original opens with a click. Move away and it folds. The pin keeps it open, except on Fan. Scroll over the keys to change the volume. On a narrow screen the keys show icons only. The Classic theme redraws the Original bar with every page and tool in one place. Picking Classic switches to Original, and leaving it brings back your bar.

| Key | What opens |
| --- | --- |
| Apps | The launcher |
| Windows | Open windows, browser tabs and desktops |
| Clock | Daylight, your cities, today’s meetings and tasks |
| Inbox and Later | Alerts and mail, and the alerts you saved |
| Tray | Volume, brightness, Wi-Fi, Bluetooth, battery, microphone, privacy, capture and Focus |
| Tools | Calendar, Agenda, Finance, Done, Clipboard, Emoji, Weather, Capture, Record, Studio, Voice, Memos, Habits, Games, Clocks, Devices, Shelf, Activity, Storage, Updates and Appearance |

## Themes

Twenty-nine themes change the type, shape, material and pictures of every page, the alerts and the deck. **Tools → Appearance** shows them in five groups, with a large picture of yours on top. An object theme also changes the bar, open and closed. Leaving it brings back the bar you had.

**Objects**

| Theme | Style | What it does |
| --- | --- | --- |
| Berserk | Guts’ Dragonslayer | The blade is raw iron. Blood runs further along it before a meeting. |
| Demon Slayer | Water and flame | Water Breathing by day. After five it turns to flame. |
| Spider-Verse | Black suit, red web | He hangs by a thread and swings when an alert lands. |
| Dragon Ball | Kamehameha | The wave grows before a meeting. |
| Venom | Too many teeth | Its eyes turn red for alerts and close in private. |
| Star Wars | A lightsaber | The blade is your battery. It turns red under 20%. |
| Interstellar | The black hole | A full battery burns brighter. Each alert is a star in orbit. |
| Formula 1 | Paint and carbon | The brakes glow and the rear light blinks before a meeting. |
| Raiden | A katana in a storm | More lightning for more alerts. |
| Koobideh | Lamb over coals | One grilled tomato for each alert. |

**Adventures**

| Theme | Style | What it does |
| --- | --- | --- |
| One Piece | Sea chart and straw hat | The ship crosses the page once a day. Mail floats by in bottles. |
| Attack on Titan | Stone, steam and cables | Four alerts or a meeting, and it looks over the wall. |
| 8-bit Quest | Your day as a game | Hearts are battery, slimes are alerts, coins are tasks. A meeting is the boss. |
| Haunted House | Nobody is home | A window lights up for each alert. Ghosts come out after dark. |

**Machines**

| Theme | Style | What it does |
| --- | --- | --- |
| Cyberpunk 2077 | Cut and lit | A drone advertises your next meeting. |
| The Matrix | Green terminal | The tube refreshes and hums. |
| Macintosh 1984 | One-bit desktop | Eyes in the title bar follow the pointer. |
| Casio | Quartz LCD | A runner covers the seconds. |
| Robot | Dot display | It watches the pointer. The gears turn faster when it is louder. |

**Little worlds**

| Theme | Style | What it does |
| --- | --- | --- |
| Aquarium | A tank behind the glass | The water stands as high as your battery. One more fish for each alert. |
| Cat | It lives here now | It watches the pointer and sleeps when you stop. Alerts are mice. |
| Ant Farm | Busy underground | They carry your open tasks. Alerts send more ants. |
| Snow Globe | A village in glass | Move fast to stir the snow. It falls harder when it snows outside. |
| Pop-up Book | Cut paper | The scenery stands up when a page opens. Alerts fly in as paper planes. |

**Quiet**

| Theme | Style | What it does |
| --- | --- | --- |
| Editorial | Warm serif | Dust drifts through lamplight. |
| Classic | The dashboard, redrawn | Opens as one panel with every tool, under the sky of the hour. |
| Orbit | Quiet charcoal | Planets circle the notch, with a moon for each alert. |
| Girih | Star tilework | A new star pattern grows from the notch every day. |
| Lava Lamp | Slow and warm | The volume is the heat. |

All pictures are original drawings. The names of films, series, games and brands belong to their owners. This is fan work, and none of them has any part in it.

The object themes are drawn with WebGL. Without it the bars are flat drawings and the pages are plain.

Pictures stay at the foot of the page, below the text. They move for four seconds after a page opens and when the pointer reaches them. Some themes also move in a small area around the notch while the Pill is open: ants, two paws, a spider, a scout on cables. It stops 25 seconds after your last move. Buttons and icons answer the pointer with a short movement, and a small mark of the theme peeks out of the tile. With **Reduce Motion** on, everything stays still.

Each theme also has a show of about three seconds, inside the page. It plays once on the first page you open after the Mac starts. To see it again, press **Play** in Appearance or type its secret word in the launcher. Appearance gives a clue.

A **palette** recolours the theme. **Theme colours** keeps its own set. It works on Editorial, Classic, Orbit, Cyberpunk 2077, The Matrix and Robot. The others always keep theirs. See [Appearance](#appearance).

## Launcher

Press **⌃⌥⌘Space** or click Apps. Type part of an app or Pill page, use the arrows and press Return. Your most used apps come first. Type a sum such as `12*(3+4)` or `200+10%` and press Return to copy the result. The last row hands the search to Spotlight. Escape clears the field, then closes the launcher and returns to the app you were in.

## Change strip and alerts

Changing the volume, brightness, keyboard, desktop or power source shows a small note under the camera for under two seconds. Up to three alerts stack there for eight seconds each. Click one to open the Inbox. Set `changeStrip = false` in local.lua to hide the notes.

## Habits and games

Each habit grows one tree a week in the Habits forest, taller with every day you mark. Games has Snake, Tetris and Minesweeper. Closing the Pill pauses them. Best scores stay on your Mac.

With `usage = true` in `local.lua`, the Pill reads the usage record once a day (after 09:00) and looks for habits worth changing or keeping. It reads the last seven finished days and needs at least four with an hour of use. A habit counts when it shows on two thirds of them, and never on fewer than four. A day runs from 06:00 to 06:00, so a late night belongs to the day before.

| Habit | When it is found |
| --- | --- |
| Stop by midnight | 30 minutes or more of use after midnight |
| Take a break every 90 minutes | 90 minutes or more without a 5-minute break |
| Check chat at set times | Going back to a chat app 6 or more times an hour |
| No meetings in your busiest hours | The same two hours of the day hold an hour or more of use |
| Start by, Stop by | Work begins or ends within the same 90 minutes. A glance under 15 minutes does not count |
| Check Agenda in the morning | Agenda, Calendar or Clock opened before noon |
| Finish tasks on their day | 7 in 10 of the tasks finished in the last 14 days, and at least five |

A card tells you, with up to three habits at a time. It waits until you are at the Mac: unlocked, used in the last minute, not private, not in a call, a meeting or a recording, and allowed by Focus. It stays until you open it or close it with ×. If the Pill restarts before that, it returns the next day. The card opens Tools > Habits, where each hint can be renamed, tracked or dismissed with ×. A dismissed hint does not return. Hints are found on this Mac only.

## Changes that fit how you work

The same record also shows how you use the Pill itself. Once a day, after 09:00, the Pill looks at the last fourteen finished days and may suggest one change. **Nothing changes until you press Try it.** It needs `usage = true`.

| Suggestion | When it is made |
| --- | --- |
| A tool earlier in Tools | You open it half as often again as every tool it passes, and at least four times more. It moves two places or more |
| A button of the open bar closer to the middle | The same, on its own side of the bar. Inbox and Later open the same page, so they stay as they are |
| Calendar, Done or Inbox opens in another view | Eight in ten visits end in that view: Gregorian or Persian, the period, the account |
| A theme or a bar for the morning, afternoon or evening | You picked it in that part of the day, kept it for half an hour or more, and hardly ever picked another one then |

Each needs at least four days, and at least half of the days on which you used the Pill. A tie suggests nothing, and trying things out for an hour counts for little.

The card says what was noticed and shows a small picture of now and after, in your own theme. It waits for the same moments as the habit card, at most one a day, and stays until you answer. A click on the card itself opens **Tools → Appearance → For you**. That is no answer, so it asks again the next day. **No** means never again.

**For you** lists what you accepted, each with **Undo**, and has the switch that turns suggestions off. What you accepted stays when they are off. Something you undo is not suggested again.

- A theme or bar for a part of the day (from 06:00, 12:00 or 18:00) comes when that part begins and goes when it ends. What you pick by hand in between stays.
- Shortcuts and letters keep their meaning, whatever the order. A tool that a later version adds shows in its own place.
- The suggestions, your answers and the accepted changes are Hammerspoon preferences (`pill.suggest…`) on this Mac. `hs -c "pill.findSuggestions()"` looks again now.
- The Agenda has no filter to remember, and the record does not say which app you start, so the launcher keeps its own order.

## Menu bar

To reproduce the minimal desktop, open **System Settings → Menu Bar**. On older releases look under **Control Center** or search Settings for “Automatically hide and show the menu bar”.

- Set **Automatically hide and show the menu bar** to **Always**. Move the pointer to the top edge to reveal it. The system clock still appears there.
- Turn off duplicate menu bar controls such as Battery, Sound, Wi-Fi, Bluetooth and Spotlight as desired. Keep any input, accessibility, VPN and security indicators you rely on. Hide ordinary apps using the app list where available or their own preferences.
- Keep the Hammerspoon icon until you finish setup. If hidden, open Hammerspoon from Applications and use its console to reload with `hs.reload()`. Reloading clears Pill alerts, and clipboard history unless it is saved.
- To undo this, restore your former menu bar visibility and switches in Settings. Removing the Pill does not change them. Apple Notification Center and its banners remain independent.

## A quick tour

- **Dashboard** — Click the clock to open Calendar. In the Original bar, the four app icons come from your Mac. The middle row opens Windows, Agenda, Calendar, Finance, Done, Emoji, Appearance, Tools (three lines) and presentation privacy (shield). The bottom row includes the launcher, region capture, settings, clipboard and alerts. Scroll over the speaker to adjust volume.
- **Calendar** — Click ⇄ to swap Gregorian and Jalali dates. Pick a day to see tasks, meetings and all-day events on the right. Under each day, a bar is a meeting in its workspace’s colour, a dot is a task and a ring is an all-day event. The names are beside the month. In Agenda, click the day to choose another: arrows move by day and week, Page Up and Down by month. Finance has a separate calendar. Hide conceals the day panel and masks financial details. Other panels, titles and notifications may still expose private information.
- **Agenda** — Enter a title and press + to add a task. A task you have not ticked by its day stays under Today, marked "since 27 Dec", on every day until you tick it. It also shows on today in Calendar and in Clock. Its own date does not change, and Org files are never rewritten. A start time creates a local meeting. The optional end must be later on the same day. Agenda also includes calendar meetings and optional Org tasks. The next meeting appears in the final ten minutes. Reminders require Hammerspoon to be awake and running.
- **Finance** — Select a day and enter a signed amount. Use negatives for spending. Plans saves weekly or monthly templates. Confirm a due item to post it. Short months use their final day. Forecast combines upcoming plans with manually entered future items and estimates net flow for 31 days. Enable the optional missing-entry reminder in Plans to check during the 23:00 hour while running and outside presentation privacy. Balances totals each currency separately through the selected date. This is a manual register with no bank connection.
- **Done** — Choose a calendar period to see completed tasks and Git changes. Configure projectRoots and authors to enable workspace filtering across local branches. Without those settings the legacy repos list counts all authors on HEAD. Line totals exclude binary changes. Weeks start on Monday.
- **Clipboard** — Optional history of text, images and files. Press **⌘⇧V** to open it with the search field ready, and again to close. **⌘1** to **⌘9** copy that row, Return copies the picked one, and the keyboard goes back to the app you came from. Hold ⌥ instead (⌥1 to ⌥9, ⌥Return or ⌥click) to paste straight into that app, and ⌥⇧ to paste without formatting. ⌥P pins a row, which stays on top and gets a ⌘ letter of its own. ⌥⌫ deletes one, ⌥⌘⌫ clears all but pins, ⌥⇧⌘⌫ clears everything. Pause keeps nothing until you resume, and Skip next ignores one copy. Change the shortcut with `clipboardKey = "ctrl+alt+v"` in `local.lua`, or turn it off with `false`. The keys and behaviour follow [Maccy](https://maccy.app). No code is shared.
- **Rooms** — A meeting whose place looks like `Site-Building-F9.Maple (8 seats)` shows its floor and room, `F9.Maple`, in Calendar, Clock, the pop-up and the open bar. The full place is on the meeting's page.
- **Meeting pop-ups** — Every meeting in the calendars you connected, and those typed into the Pill, pops up five minutes before and again at the start. The ring counts down, and Join opens the link in that account's browser workspace. A meeting that began while the Mac slept or was locked shows when you return. Press **⌃⌥⌘J** to join the meeting that is on or starts within 15 minutes, from anywhere. Set `meetingZone` to a time zone such as `Europe/London` to show each meeting in that city’s time as well. Settings: `meetingLead`, `joinKey`, `meetingZone`.
- **Task reminders** — Open tasks due today or earlier appear at 10:00, 13:00, 16:00 and 19:00. Click a circle to finish one. Tasks in Org count while Emacs runs. Press **⌃⌥⌘T** to see them now. Settings: `taskReminders`, `taskKey`.
- **Notifications** — Accessibility mirrors visible macOS banners into a memory buffer of 200. The Inbox shows one card per app and one row per person or chat, with the newest message and its time. Click the number to read the rest, or the row to open the app. Later and × act on a message, a chat or a whole app. Enable banners in System Settings → Notifications for each app. Alerts suppressed by Focus, hidden or delivered only inside an app may never arrive. Use Assign apps to workspaces to route an app by display name. Later stores a local copy until removed. The inbox also shows linked Apple Mail previews. Clearing alerts leaves mail untouched. Native Notification Center stays available.
- **Emoji** — Pick a category and click an emoji to copy it.

Use the top-left clock to go back. Click the upper-right close control or press the toggle shortcut to collapse. Escape also works when the panel has keyboard focus.

## Make it yours

Copy the example once, edit it and reload Hammerspoon.

```sh
cp -n hammerspoon/local.example.lua hammerspoon/local.lua
```

Choose up to four app names from /Applications or ~/Applications, add absolute Git repository paths to `repos`, or adjust `cameraWidth` and `barHeight` in points. The panel follows the primary display. The gap is 185 points on a built-in display and closes on other displays.

For alerts from another Hammerspoon module, call `pill.notify("Build", "Tests passed")`. Open a panel with `pill.show("calendar")`.

## Notifications and Focus

Click the bell to see all captured alerts. The inbox filters change this view without reassigning the desktop. Unassigned and All alerts appear across filters. To change a desktop assignment use Windows. macOS displays its own notifications once. The Pill adds them to the inbox silently. Pill-generated reminders appear for eight seconds below the notch or open panel. Banners follow the active display and can appear over full-screen apps. Click the banner to open the inbox. Alerts from another assigned workspace show a generic message.

Click the crescent beside the privacy shield on the expanded dashboard. The bottom row switches to Focus controls. You can also open the bell and choose Focus. Select 25, 50 or 90 minutes, or Until ended. Choose Quiet to hide all Pill banners, Meetings only to allow local Pill meeting reminders, or Follow desktop to allow only alerts assigned to the current desktop. End restores normal delivery. The inbox still collects visible banners. Focus preferences survive reloads. Presentation privacy suppresses all Pill previews.

This control affects the Pill only. macOS still controls its own notifications. If Focus in macOS suppresses an app’s banners, the Pill may never receive them.

## Advanced reports and Tools

Copy the commented examples in [local.example.lua](hammerspoon/local.example.lua) into your ignored local.lua. Match context names, account labels and projectRoots keys. Set authors to your Git author email addresses. Use non-overlapping roots. The scanner uses /usr/bin/python3 and Git, descends three levels and counts shared worktrees once. It checks local branch history, reports merges separately and counts branches whose tips fall in the period. Remote-only work requires a local branch. Done → Refresh bypasses the five-minute cache. Scheduled hours count elapsed timed events within the synced range, merging overlaps. They do not establish attendance.

Optional merged PRs require Homebrew gh at /opt/homebrew/bin/gh, gh auth login and githubOwner matching the signed-in login. Only GitHub origins under projectRoots count. A failed or incomplete search reports unavailable.

With keyboard focus on the dashboard, use arrows or Tab and Return. W opens Windows, A Agenda, C Calendar, F Finance, D Done, I Inbox, B Clipboard, P Appearance and T Tools, the page with every tool. Appearance lets you edit four colors and reset to the selected theme.

- **Habits and Clocks** — Click a day to cycle through done, missed, frozen and blank. Add a time zone and move the slider to compare times. Live returns to now.
- **Memos and Shelf** — Memos persist locally. Copy something first and choose Keep current clipboard for a temporary transfer. Shelf holds up to twelve items for fifteen minutes in memory. File references depend on the original files.
- **Recording** — Tools → Record films the whole screen or an area you drag over, with the microphone or a webcam circle in its corner if you switch them on. The resting bar shows the time. Click it and press Stop, or press **⌃⌥⌘R**. Films are saved in Movies. macOS asks once for Screen Recording, Microphone and Camera. Setting: `recordKey`.
- **Capture and Studio** — Choose Review region, drag across the desired area on the display under the pointer and release. Escape or right-click cancels. The selection opens on a fresh Studio page without changing the clipboard. Paste a copied image in Studio, draw, Shift-drag to crop and save a PNG in Pictures. Undo retains up to 64 snapshots per page. Save all pages replaces the local Studio snapshot in ~/Library/Application Support/Pill/studio.json. Append saved pages restores a copy without undo history. Save before reloading.
- **Voice** — On Apple Silicon install whisper-cpp and sox with Homebrew. Place the multilingual whisper.cpp base model in ~/Library/Application Support/Pill/ggml-base.bin. Allow microphone access when recording. Stop transcribes locally and puts text on the clipboard. Edit the text, then save it as a task for today, as a note on the meeting that is on or was last, or as a memo. A meeting's notes show on its page in Calendar. Discard removes the displayed transcript only. Clipboard history may retain a copy.
- **Devices and Activity** — Select input/output, mute supported devices or use media keys. Choose Music or Spotify for track information and direct controls when the app is running. Automation permission may be required. Supported primary displays also expose a brightness slider. Refresh Activity to see running developer tools and open existing compilation or Agent Shell buffers in the linked Emacs workspace. A 30-second check watches existing buffers for blocked or ready agents and build stops. Short transitions between checks can be missed.
- **Storage and Updates** — Scan selected directories or check macOS and Homebrew. Both operations are read-only.

## Privacy and storage

The shield hides sensitive panels manually. macOS banners remain visible unless you also enable Focus. App assignments, saved alerts and the journal (including habits, memos and plans) use unencrypted Hammerspoon preferences. Avoid saving secrets.


The Git-ignored local.lua holds machine-specific options. Tasks, meetings and transactions live in Hammerspoon preferences under `pill.entries` as ordinary local data. They are unencrypted. Local entries are kept separate from synced Apple Calendar data. The × beside an entry deletes it immediately.

Clipboard capture defaults to off. Set `clipboard = true` only if you want it. It stays in memory unless you also set `clipboardSave = true`, which keeps the newest 200 items, unencrypted, in `~/Library/Application Support/Pill/clipboard`, a folder only your user can open. The watcher skips password apps, common concealed, transient and autogenerated formats, text over 100 KB and images over 12 megapixels. Other apps can put secrets on the clipboard without marking them. Avoid enabling history on sensitive machines.

Set `usage = true` to record how you use the Mac, in `~/Library/Application Support/Pill/usage.jsonl`, one JSON line per event with `at`, the second it ended. It holds Pill pages, the view you left Calendar, Done or Inbox in, and controls, with times; the app in front and for how many seconds, with the workspace of that desktop (`app`, `seconds`, `space`); every habit tick (`habit`, `day`, `state`: 0 none, 1 done, 2 missed, 3 frozen) and habits added or dropped; and when a task, meeting or finance entry was added, finished, undone or removed (`task`, `kind`, `due`: days from today to its day, negative when past). App time counts only while the Mac is in use: it stops at a lock, after five minutes without keys or clicks, and during sleep, but a call counts while the microphone is on. The Pill itself never counts as an app. What a page asks for by itself is left out, and so is a live test. It never holds window titles, messages, links, copied text, task or meeting titles or amounts, and never leaves the Mac. It does hold app names and your habit names. A file over 5 MB is kept as `usage.jsonl.<date>`, never overwritten. It is off by default. `hs -c "print(hs.inspect(pill.usage()))"` counts the current file, with seconds for each app. `python3 ../pill-ui/usage_report.py 30` reads every file and prints the last 30 days: time per app, workspace and hour, habit streaks, tasks finished late, and the Pill pages used most. Its days also run from 06:00 to 06:00.

Click a timed meeting to see its link and any notes from Calendar. Long notes scroll with the page. Notes are read-only and kept in memory.

## Mail and calendar accounts

In macOS Internet Accounts, enable Mail and Calendars for each account. Add an `accounts` list in the ignored local.lua, with one entry such as `{label="Work",email="you@example.com"}` per address. Set `source` to an exact, unique Calendar account title to include its additional calendars. An optional `web` table accepts HTTPS links named `mail` and `calendar` for accounts that require interactive sign-in.

The bell shows unread counts and the three latest inbox previews from Apple Mail. Keep Mail running. Calendar shows events from the preceding three months through the next twelve months, plus local tasks and meetings. Grant Calendar access and permission to automate Mail when prompted. The helper polls every three minutes and keeps mail previews in memory. A connector that asks a server over the network is gentler: it syncs every 15 minutes, asks for a week back and five months ahead, and backs off to once an hour when the server stops answering. The last events read by a connector are saved in Hammerspoon's settings, without the invitation text, so they stay visible when its server cannot be reached. Refresh manually in either panel. The helper never sends email or edits provider events.

### Connect each account

1. Go to **System Settings → Internet Accounts → Add Account**. Choose Google for Gmail or Workspace, or Microsoft Exchange for a supported work account. Sign in through the provider and enable both Mail and Calendars. Follow your employer’s access requirements. Repeat for each identity.
2. Confirm the account receives mail in Apple Mail and its meetings appear in Apple Calendar first. Keep Mail open. In the checkout, run `open -e hammerspoon/local.lua`. Uncomment one complete example per identity in the accounts section. Replace the sample labels and email addresses. Keep the accounts in a stable order for consistent colors.
3. Calendar matches the source or calendar title against the address. If it misses calendars, add `source` using the exact account heading in Calendar’s sidebar. Give each account a unique name first. A shared source name can assign events to the wrong label. Mail matches the account’s email addresses and looks for an Inbox.
4. Save and reload Hammerspoon. Open Calendar and the bell. Use **Allow access** or **Open Mail** when offered. If denied, check **Privacy & Security → Calendars** for full read access and **Automation → Mail** for the requesting app. The bridge only reads events and messages. Use **Refresh** and look for **Synced** or unread counts under the correct label.
5. If a provider allows web access only, add its HTTPS destinations under `web` as in [the example](hammerspoon/local.example.lua). Web shortcuts open your browser. They cannot sync or guarantee the browser identity. Never put passwords, tokens or private subscription links in this file.

**Meetings** — Timed events get a solid dot and account-colored card. The first three accounts use blue, mint and violet. Local meetings use peach. All-day events have a hollow marker and a separate list. A scheduled block can be displayed as a meeting even without guests. Click the card for times, the full link and selectable notes. Join opens a recognized conference URL from the invitation URL, location or notes in your default handler unless Firefox routing is configured. Other supported HTTPS destinations may show Open link. Check the signed-in profile before joining. Use Calendar to return to the same day.

### Optional Firefox routing

If your Firefox already has Sine Workspaces, enable `firefoxRoutes` in local.lua. Each key must match an account label. Give it the existing workspace ID and container name. Both Join actions and web fallback links use that mapping. The helper expects `ffws` (from Foxfold, linked in the [README of this repo](../../README.md)) and `Profile` in `~/Library/Application Support/Firefox Workspaces` or a custom `firefoxDirectory`. Keep that profile running. With routing enabled an unmapped account brings up a chooser. Failed requests do not fall back to an unrelated browser login. The selected container still needs an active provider login.

### Presentation privacy

The shield in the dashboard persists across reloads. Before sharing, click it and check for Private beside the clock. Sensitive panels show a privacy sheet and Wi-Fi and Bluetooth hover details are suppressed. Click again to restore. This protects Pill views only. Other applications, macOS notifications and system menus remain visible. The Pill also goes private by itself within about two seconds while any app shares or records the screen, and returns after. It does not do so for its own recordings, and the shield still wins. It asks the window server, with a call Apple does not document, whether the screen is being captured. Turn it off with `hideWhenSharing = false`.

### Windows

Select the overlapping windows icon in the dashboard to browse pinned apps and running apps with standard windows. A dot under an app says it has a window, a line says that window is in use, and a number counts from two. The frame shows which app you are looking at. The panel is as large as its contents. Use the desktop buttons to switch Spaces. Right-click a window or click ••• to minimize or maximize. On macOS 27 choose Move in Mission Control and drag the window yourself. Direct cross-desktop moves can incorrectly report success on this version. Arrows change the app or selected title. Enter or a number focuses a window. The four dashboard app icons launch an app with no visible windows, focus a single window or show the picker for a group. Accessibility is required to enumerate windows across Spaces.

The dots at the bottom of the screen are the **deck**, one dot for each desktop. A coloured dot has unread mail. Click them to open a card for every desktop, with its workspace, apps and unread count. Point at a card to see its windows, Firefox tabs and mail side by side. Click the card to go there. Click a window or tab to focus it, or press 1 to 9 for a window. The arrow keys move between desktops. The handle takes the shape of your closed bar. Click outside to collapse. The tab hides in full-screen Spaces. Set `desktopBar = false` to disable it. Enable the Emacs view below to switch perspectives independently.

Optional `contexts = {{name="Project", account="Work"}}` adds per-desktop Firefox tabs and mail. Match each account label to its Firefox workspace ID in firefoxRoutes. The first regular Spaces use the configured order. Pick an account in Windows or Inbox to remember an override for the current Space ID. All mail clears its filter. macOS can replace Space IDs when recreating desktops.

Select Firefox in Windows, or open the deck and point at a named desktop. Tab selection uses Sine’s global search and Accessibility to focus an existing tab. Firefox stays on its own Space, so macOS may switch there. Account buttons also request a Firefox switch with Control-Shift-number. If Firefox is unavailable, the inbox still filters. Apple Mail provides up to three message previews per linked inbox. Web-only accounts show an Open webmail action instead. Refresh in Windows rereads the tab list.

## Troubleshooting

- **The Pill is gone** — Run `./app.sh` once. It makes Pill in the Applications folder of your home. Open it from Spotlight to start or restart the Pill. Opening Hammerspoon itself does nothing while it is running. After a deep sleep, for example with an empty battery, macOS can leave the window blank. The Pill notices within about half a minute and restarts itself, which empties the Inbox. To start it with the Mac, turn on **Launch Hammerspoon at login** in Hammerspoon's settings.
- **No clock** — Check Hammerspoon’s console for errors, especially after editing local.lua. Verify the symlink target with `readlink ~/.hammerspoon/init.lua`. Keep the entire checkout together.
- **Missing desktop dots or outside clicks** — Enable Accessibility, reload and check Mission Control. The dashboard shows up to twelve Spaces on the primary screen. Region capture may need Screen Recording permission.
- **No clipboard history** — Set `clipboard = true`, reload, then copy fresh, ordinary text. Password managers and other sensitive sources may intentionally be absent.
- **Missing meetings** — Check the date window, account name and Apple Calendar permissions. A web-only sign-in is insufficient. Repeated entries may come from multiple subscribed calendars. Calendar matches duplicate identifiers and occurrence times within each account.
- **Update** — With a clean checkout run `git pull --ff-only` and reload Hammerspoon. Compare local.example.lua with your ignored local.lua for newly available options.

## Development

Lua owns the window, app actions and persistence. [pill.js](../pill-ui/pill.js) renders the panels, [dock.js](../pill-ui/dock.js) draws the bars, [objects.js](../pill-ui/objects.js) the ones drawn as an object, [hang.lua](hammerspoon/hang.lua) the part of them under the notch, [style.css](../pill-ui/style.css) sets the layout, [tokens.css](../pill-ui/tokens.css) and [looks.css](../pill-ui/looks.css) hold the themes, [bars.css](../pill-ui/bars.css) the bars, [motion.css](../pill-ui/motion.css) the movement of buttons and icons, [scenes.js](../pill-ui/scenes.js), [worlds.js](../pill-ui/worlds.js) and [anime.js](../pill-ui/anime.js) draw their scenery, and [activity.py](hammerspoon/activity.py) scans configured Git projects for Done reports.

Run `sh tests/check.sh` with the Pill loaded and Python 3, Node and Chrome installed. It leaves entries unchanged. [AGENTS.md](AGENTS.md) explains how to add a theme or a bar, [CODING_STANDARDS.md](CODING_STANDARDS.md) is for review, and [tests/README.md](tests/README.md) lists every other test and what it covers.

## Remove

Quit Hammerspoon. If installed with the script, check the target with `readlink ~/.hammerspoon/init.lua` and remove only that symlink. For manual integration, remove the dofile line instead. Preferences remain on disk.

The bundled fonts use the SIL Open Font License. See [fonts](../pill-ui/fonts/README.md) for the list and their notices. Macintosh 1984 uses ChicagoFLF when you have it installed, and Geneva otherwise.

## Appearance

Open **Tools → Appearance**, or the palette icon in the Dashboard. Click a theme, a bar or a swatch to apply it immediately. The selection is saved in the local Hammerspoon preference `pill.theme`. **For you** at the bottom of the list has the [changes that fit how you work](#changes-that-fit-how-you-work).

Fixed palettes include Ember, Matcha & cream, Deep teal, Cherry mocha, Digital lavender and Midnight cobalt.

**Living sky** follows the Mac’s clock and the real sunrise and sunset. In Editorial, Classic and Orbit the whole Pill, including the collapsed bar, moves through midnight, dawn, sunrise, morning, noon, afternoon, sunset and dusk, and is light by day. **Minimal sky** has the same colours with a line-drawn sun that rises on the left, stands in the middle at noon and sinks on the right. Choose either in Appearance, Colours. On the Weather page, Real sky and Minimal sun switch the drawing under any palette. Click the landscape to see current conditions and a five-day forecast. Drag the timeline to preview the hour only. **Live** or leaving Weather resets the preview.

Weather uses [Open-Meteo](https://open-meteo.com/en/docs) with public city coordinates. Automatic mode uses the city in the Mac’s time zone, which may differ from your location. **Find** sends a city name to [Open-Meteo geocoding](https://open-meteo.com/en/docs/geocoding-api). Select a result to keep it locally or choose **Use time zone** to follow the Mac again. No GPS, mail or calendar data is used. Weather refreshes about every 15 minutes in all themes. An asterisk marks a cached reading after a failed refresh. Forecast times belong to the city. When its zone differs from the Mac’s or solar data is unavailable, the sky uses 06:00 and 18:00 local time.

**Follow the sun** blends the colors throughout the day using the Mac’s local clock. Midnight cobalt moves through lavender at dawn, matcha in the morning, teal at noon, ember in the late afternoon and cherry mocha in the evening. The cycle wraps smoothly at midnight. It uses no location service.

The panel grows from the top center and fades its controls into view. Enable **Reduce motion** in macOS Accessibility settings to skip animations.

## Quick controls

Sound, Display brightness, Clocks, Living Sky and Studio brush width share the Soft Gradient slider. The fill follows the active theme. In Clocks, the midpoint is the current time. Done uses the same track height and keeps its two colors for additions and deletions.

These controls live in the Tray capsule. In the Original bar, hover over an icon or focus it with the keyboard. The detail stays beside the launcher button while you move to it. Clicking Wi-Fi or Bluetooth opens its list in the Tray. Battery and Sound open System Settings.

- Hover over Sound to drag the output slider. Click the small speaker beside the slider to mute or unmute.
- Wi-Fi shows the connection state and network name when available. If macOS hides the name, click **Show name** to request Location Services permission for Hammerspoon. The pill reads the network name locally and does not save it.
- Click Wi-Fi in the Tray for the networks near you. A scan takes about ten seconds. Join a saved or open one with one click, or type the password of a new one. Networks with a work login that are not saved yet open System Settings. The switch turns Wi-Fi off. To join, the password is passed to Apple's `networksetup` for a moment and never saved by the Pill.
- Click Bluetooth in the Tray for your devices, with battery levels where they report them. Connect or disconnect one, or choose Find new devices to pair. This needs `brew install blueutil`, and Hammerspoon added with + in **Privacy & Security → Bluetooth**. Turning Bluetooth off disconnects wireless keyboards, mice and headphones.
- Click outside to collapse an expanded panel. This needs Accessibility permission and a config reload after granting it. The click continues to the other application.

With clipboard history enabled, `./tests/open.sh` clicks both sides of the notch and verifies the clipboard search field. On an unlocked Mac, `./tests/quick.sh` moves the pointer and tests click-through with a temporary target. `./tests/settings.sh` opens the Battery and Sound settings and checks their English window titles.

Run `./tests/install.sh` to check first installation and protection of existing configurations in a temporary home. `sh tests/center.sh` samples live opening alignment. The optional sound and Spaces scripts affect real audio settings and desktops. Read them before running.

### Emacs perspectives and Org

Install the graphical editor with `brew install --cask emacs-app`. Run `sh emacs/setup.sh Personal Work App:Work` from this checkout with your own names. `App:Work` makes App a project inside Work. It verifies a pinned copy of perspective.el in ~/.config/pill-emacs, saves the names there and creates missing files under ~/Org/Pill. Keep this folder private. Put the same names in hammerspoon/local.lua as `emacs = {workspaces={"Personal","Work"},projects={App="Work"}}` and reload Hammerspoon. The first request launches a separate Emacs with -Q and the named pill server. Existing Emacs init files are skipped. Approve the normal macOS first launch if prompted.

- Open the deck, then Emacs. Click a workspace to focus it or right-click to select one of its buffers. Back returns to the desktops. The two lists stay independent.
- Agenda and Calendar read TODO headings from these files. Type a title in Agenda or Calendar and click + beside a workspace to save directly with the selected deadline. Leave the title blank to start a heading in Emacs. Under **Projects**, choose one to write in its file inside the owning workspace. Type a title, press Ctrl+C then Ctrl+D for a deadline and Ctrl+X then Ctrl+S to save. Reopen Agenda to refresh. Ctrl+C then A opens Org Agenda in Emacs.
- Click a task title to jump to its source. The checkbox changes TODO/DONE and saves the file. Save pending editor changes before using the checkbox. The existing entry form still stores tasks locally in Hammerspoon.
- To disconnect, set `emacs = false` and reload. Quit the dedicated editor normally after saving. Your Org files remain on disk.

### Mahdi’s extended workspace controls

After setting up Emacs, run `sh emacs/workspaces.sh` from this checkout. It downloads four checksum-verified modules from [Mahdi’s pinned Emacs setup](https://github.com/mpourismaiel/dotfiles/tree/7c68fec4ff0d7e548537a8e4d357a3fc54701314/emacs) into the isolated profile. GNU and NonGNU ELPA supply Evil, Projectile, Vertico, Consult and Magit. Save your work and quit the Pill editor normally. Open Emacs from the bottom bar to start the updated profile.

Press Escape for Evil normal mode. Press i to type again. These keys apply inside the dedicated editor.

- Space then Tab then 1–9 selects a workspace in creation order. Use 0 for the last one, [ or ] to cycle, backtick to return, or a period to search. Press Escape before Space in Insert mode. Ctrl+C then W then a number works from Insert mode. F6 replaces Space, so use F6 then Tab then a number. These bindings apply inside the dedicated Emacs profile.
- After Space then Tab, use n to create, Shift+N to name a new workspace, r to rename, d to close or Shift+D to choose one to delete. Save edits before closing a workspace. Opening an Org task recreates its account workspace if missing.
- Space twice opens grouped buffer and file search. Space B H shows the dashboard. Space T then Shift+W toggles the floating workspace panel. Its commit action can stage changes including new files.
- Space P P opens the project and worktree picker. Choose Edit bundles to associate multiple folders with separate workspaces. A bundle named after a workspace that owns projects opens a picker within that one workspace. Other bundles visit each project in turn. Ctrl+C then W then F routes a file to its project workspace without initializing a Git repository.
- Right-click an Emacs workspace in the deck for buffers, Dashboard, Magit or Close workspace. Confirm close only when finished with those buffers.
- Space then Tab then S saves the session, and Space then Tab then L restores it. Use lowercase letters. Layouts and project associations save after five idle minutes and at normal exit. Save file changes separately. Terminals and running processes do not resume.

Private project defaults belong in ~/.config/pill-emacs/projects.el. The picker stores edited bundles in project-bundles.eld in that directory. Firefox and macOS Spaces stay independent. Optional Agent Shell, Ghostel and Godot are separate integrations.

### Optional private connector

If an account works only through a private tool, you can feed it to Pill yourself. Put a Python script in `hammerspoon/private/`, which Git ignores, and add `connector={script="private/work.py"}` to that account. Set `python` too if it needs its own interpreter. The script reads the account email from standard input and prints one JSON object.

```json
{"status":"ready",
 "events":[{"uid":"1","account":"Work","title":"Review","start":1767260000000,"end":1767263600000}],
 "inbox":{"label":"Work","unread":2,"messages":[{"subject":"Notes","sender":"Sam","unread":true}]}}
```

Times are in milliseconds. Return `{"status":"signin"}` when it needs a new sign-in. Pill prefers Apple Mail and Calendar data when the account also appears there. Never store passwords in the script.
