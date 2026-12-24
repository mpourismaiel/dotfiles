# sine-workspaces

A [Sine](https://github.com/CosmoCreeper/Sine) mod that adds **Sidebery-style
workspaces** to Firefox's native vertical tabs. Each workspace has its own
pins, tabs and folders. Sine Workspaces manages tab visibility, so leave
Sidebery disabled. The built-in appearances run without Natsumi.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/hero-porcelain-dark.webp">
  <img src="docs/images/hero-porcelain-light.webp" alt="Firefox with the Porcelain look: a lake illustration above the tab list, shortcuts for a calendar, a shared-screen call and playing music, a nested Norway trip folder, and the workspace dock at the bottom">
</picture>

Porcelain Light, Graphite Dark and Copper Dark:

![Three sidebars side by side. Porcelain Light has a mountain lake header and a workspace dock at the bottom. Graphite Dark has a workspace rail on the left and All, Loaded and Sleeping filters. Copper Dark has the workspace strip on top and tab counts at the bottom](docs/images/looks.webp)

| Live Tabs and super-pins | Nested tabs |
|---|---|
| <img src="docs/images/live-tabs.webp" alt="A super-pinned calendar, a call sharing the screen with camera and microphone on, and a playing music tab, all above the pinned tabs"> | <img src="docs/images/nested-tabs.webp" alt="A Release 2.4 folder with two tabs nested under a pull request, and a sleeping tab marked with a moon"> |
| Calls and music stay in reach from every workspace, next to the tabs you super-pin | Links open under the page they came from, in folders too. Moons mark sleeping tabs |

Switching workspaces, in Copper Light:

![The same window in the Personal, Development and Photography workspaces: tabs and pins change, the super-pinned calendar, the call and the music stay](docs/images/switch-workspaces.webp)

## Appearance

Enable vertical tabs and expand the sidebar. Open **Firefox Settings →
Workspaces** (`about:preferences#workspaces`) for previews and workspace editing. You can also
right-click a workspace icon and choose **Appearance**, or use the controls
at the top of **Manage workspaces…**. Appearance changes apply immediately across this
profile. Switching looks leaves unsaved workspace edits alone.

- **Follow Firefox** is the default. It uses Firefox’s layout and colors
  and keeps the workspace controls, tab guides and container indicators.
- **Copper Light** and **Copper Dark** put the workspace strip above the pins. Click the loaded or
  sleeping count in the footer to open a list. Click it again to return.
- **Graphite Light** and **Graphite Dark** have a separate workspace rail, compact rows and **All**,
  **Loaded** and **Sleeping** filters. The rail scrolls if necessary.
- **Porcelain Light** has a light sage frame and a mountain lake. **Porcelain Dark**
  uses deep green and a moonlit landscape. Both put the workspace dock at
  the bottom. Click the sidebar icon on the illustration for reading mode.
  The same button at the top of the slim rail brings back the tab list.
  Reading mode is local to the window.

All six built-in looks include **Find a tab**, a new-tab button and a moon beside
unloaded tabs. Pins wrap as the sidebar narrows. A filter lists matching
tabs in the current workspace, including folded children. Choosing a
result opens that tab and reveals its ancestors. Filtering alone won't
load tabs. In Copper and Porcelain, open **Parked branches** to see
folded branches with sleeping roots. Pick one to expand it without loading it.
The original rows keep their native order for dragging and shortcuts.

### The ••• menu

Click **•••** beside the workspace name in any built-in look. Pick a color
circle to change the current appearance, or click its light or dark
counterpart, such as **Porcelain Dark**. Both save straight to your
preferences. Each mode keeps its own color, so the counterpart opens in the
one you last chose for it. **All appearance options** opens the full list of
looks, fonts, container indicators and Live Tabs. Tab search, unloading,
snapshots, settings and Manage are below the divider and act on the current
workspace. Right-click any workspace icon for the same commands there.

Left and right arrows pick a color. Up, down and Tab move through the rows.
Escape closes the menu and returns to the button. A click elsewhere, a
workspace switch or resizing the Firefox window also closes it. A page that
changes size on its own, such as Manage, leaves it open.

### Switching motion

Pins, folders and tabs slide in from the side of the workspace you chose:
from the right for a later one, from the left for an earlier one. The title and
count rise into place. This also applies to **Follow Firefox**, shortcuts
and jumps from search. Any tab to select is selected before the motion starts. Only
rows on screen move, the last one starts within 240 ms, and a new switch or a
drag cancels the rest. The page, search field, Live Tabs, super-pins and dock
stay still. Your system’s reduced motion setting turns it off.

### Colors and fonts

Choose **Original**, **Ocean**, **Iris**, **Rose** or **Sand** under
**Color scheme**. Each built-in light and dark appearance saves its choice
separately. For example, you can keep Porcelain Light in Rose and Porcelain
Dark in Ocean. **Follow Firefox** leaves colors to Firefox.

**Workspace font → Follow theme** starts on. Turn it off to choose a family
and a size from 12 to 18 px. The first custom setting is Inter at 14 px.
The other choices are System, IBM Plex Sans, Noto Serif and JetBrains Mono.
Firefox uses locally installed fonts and falls back to a system face if a
family is missing. The sample in Settings updates as you make changes.

The custom font applies across layouts to vertical tab titles, folders,
workspace controls, search, dialogs and Manage. Larger sizes give tabs
more height. Porcelain keeps its serif workspace title and only follows the
size. Narrow sidebars compact secondary controls to keep labels
readable. Web pages and the address bar keep their own fonts. Turning
**Follow theme** back on preserves the last custom family and size for later.

### Pinned tabs

**Settings → Workspaces → Pinned tabs** previews each style using the current
palette. **Framed** uses the search field’s surface with a subtle border.
**Filled** uses a tint of the theme accent. Both distinguish hover, selection
and unloaded tabs. **Minimal** keeps the previous look. The container
indicator is independent of these choices.

The default is six framed squares per row. Choose two to eight columns.
The squares resize with the sidebar and fill the same width as regular
tabs. A partial row starts at the first column and keeps the same tile size.
**Minimum tile size** controls when the grid wraps to fewer columns. It
defaults to 32 px and respects previously saved tile sizes as minimums.
The collapsed sidebar and reading mode use one column. Choose **Firefox
layout** to use Firefox’s automatic widths.

### Live Tabs and super-pins

Right-click a tab and choose **Super-pin tab** to put a shortcut above the
media rows in every workspace in this window. This also works for a
multi-selection, an ordinary pin or a sleeping tab. The original stays in
place. Click the shortcut to visit it, or click the pushpin to remove the
shortcut. You can also right-click the original and choose **Remove super-pin**.

Super-pins follow their tabs through workspace moves and session restore.
They stay visible when automatic Live Tabs are off. If a super-pinned tab
starts a call or plays audio, its shortcut shows the activity in place.

Every shortcut shows the same icon as its tab and follows it when the icon
changes. That includes SVG favicons and the colored initial or borrowed PNG
described under [Short names and sleeping tab icons](#short-names-and-sleeping-tab-icons).
Shortcuts never request an icon from the site or wake a sleeping tab.

The expanded vertical sidebar shows one shortcut per live tab across the
current window’s workspaces. Screen sharing comes first, followed by camera,
microphone and audio. Click a shortcut to reveal its original tab, even in a
folded branch or collapsed folder. Click the speaker to mute playback without
leaving your workspace. This keeps your microphone and camera unchanged.

The list scrolls when busy and disappears when empty. A divider separates
shortcuts from visible pins only when both are present. Collapsed sidebars
and reading mode keep the compact tab badges.

In **Settings → Workspaces → Live Tabs**, choose **All media** (default),
**Camera, mic and screen** to omit audio-only tabs, or **Off** to keep just
the regular indicators. The same choices appear in the workspace
**Appearance** menu and **Manage workspaces…**.

### Tab and page details

Inactive vertical tabs fade their icons and titles until you hover or select
them. Unloaded tabs fade a little more. Only parent tabs reserve space for
a chevron. These details also apply to **Follow Firefox**.

Playing tabs have a blue speaker. Click it to mute or unmute as usual.
Live microphone (amber), camera (purple) and screen, window or tab sharing
(red) each get a separate icon, even on the selected tab. Muted audio and
paused devices lose their live highlight. Pinned tabs and narrow rows use
small corner badges.

Other workspaces show their highest-priority activity on the workspace
button. Hover for the full list. To jump to the source, press
**Ctrl+Shift+F** and search for **playing audio**, **microphone**,
**camera** or **sharing screen**. The search includes folded tabs.

- **Container indicator** uses a **Left line** on ordinary tabs and a short
  underline below pinned icons. **Gradient** fades the container color from
  the left near the favicon and centers a soft tint behind pinned icons.
  **Circle** places a solid disk in the container color behind the favicon,
  extending 3 px on each side. The circle fades on unloaded tabs.
  Tabs outside a container stay untinted. Forced colors keep the line.
- **Round website corners** is off by default. Turn it on to inset single
  pages and round both panes of a split separately. Firefox keeps its native
  divider and active pane outline. Fullscreen suspends the custom corners.

These settings are Firefox profile preferences, separate from `workspaces.json`.

- `sine-workspaces.appearance` accepts `native`, `copper-light`, `copper`,
  `graphite-light`, `graphite`, `porcelain` or `porcelain-dark`. Existing
  IDs keep their original light or dark mode.
- `sine-workspaces.palette.<appearance>` stores `ocean`, `iris`, `rose` or
  `sand`. Choosing Original clears the override for that appearance.
- `sine-workspaces.font.follow-theme` is a boolean. `sine-workspaces.font.family`
  stores `system`, `inter`, `plex`, `serif` or `mono`. `sine-workspaces.font.size`
  is an integer in pixels.
- `sine-workspaces.container-indicator` accepts `line`, `gradient` or `circle`.
  `sine-workspaces.rounded-websites` is a boolean.
- `sine-workspaces.live-tabs` accepts `all`, `capture` or `off`.
- `sine-workspaces.pins.style` accepts `framed`, `filled` or `minimal`.
  `sine-workspaces.pins.columns` accepts 2–8 or 0 for automatic widths.
  `sine-workspaces.pins.size` sets the minimum in pixels and accepts 32, 36, 40 or 48.

## Features

- **Workspace switcher** in the sidebar, with a navigation bar fallback.
  Switching reuses the chips and reads membership once for the whole window.
- **Hide/show engine** over native tabs (`tab.hidden`) — tags every tab with its
  workspace via `SessionStore` custom values, so membership survives restarts.
- **Switching** returns to the last selected tab if it is loaded, then tries
  the nearest loaded tab in that workspace. If nothing is loaded, it reuses a
  New Tab already in that workspace, waking it if necessary. Tabs in folded
  branches don't count, so a visit never expands a branch. Explicit clicks and
  tab shortcuts can still load a discarded page.
- **Viewing** an empty or fully unloaded workspace without a New Tab opens and
  wakes nothing. The sidebar lists its tabs with none selected, and the page you
  came from stays in front. See [Viewing a workspace](#viewing-a-workspace).
- **Closing the current tab** selects the next visible loaded tab below it,
  then searches upward. If neither exists, a fresh tab keeps the workspace
  open. Closing the last tab in the whole window follows Firefox's preference.
- **Nested tabs** use Firefox's real tabs, including inside folders. A related
  link opens as the first child. `Ctrl+T` makes a sibling after the current
  branch. From a pin, the new tab goes first below the pins, outside folders.
  Explicit script positions and restores are preserved.
- **Branch controls** live on the arrow and the tab context menu. Dragging a
  parent in the strip carries its descendants. Closing just the parent
  promotes its children. The tree and folds follow Firefox session restore.
- **Global search** opens with `Ctrl+Shift+F` or **Find a tab…** on a workspace
  chip's context menu. Search by title, URL, workspace, folder or container.
  Space-separated terms can match different fields. Use ↑ / ↓ and Enter to
  jump, or Esc to cancel. Searching includes folded and unloaded tabs in
  other windows and keeps private windows separate.
- **Duplicate suggestions** appear when you open the same full web or file
  URL in the same workspace **and** container. Queries and fragments count.
  The first page after an HTTP redirect also counts. A background copy waits
  until selected. A notice in the bottom-right of Firefox offers **Switch
  and close copy** or **Keep both** for 12 seconds. Ignoring it keeps both.
  The switch checks both tabs again and leaves pinned copies and parents open.
  Later navigation in an existing tab does not trigger a new offer.
- **URL rules** (glob / regex) route a new tab to a workspace **and a
  container** (per rule: a container, "No container", or the workspace's
  default) — **on creation only**; manual moves are sticky.
- **External links** (Slack, Telegram, …) open in the first matching rule's
  workspace + container, else the active workspace + its default container —
  and take you there. The container is enforced (Firefox would otherwise reuse
  the container of a tab already open on that host).
- **Folders stay in their workspace.** Known links open directly in the
  destination. If a URL typed into a fresh tab matches a rule, only that
  tab moves. Changing containers at this point requires reopening the URL.
  A rule may override a workspace default. Explicit container choices and
  Multi-Account Containers assignments take precedence for internal links.
- **Script API + `ffws` CLI** — list / open / move / group / close tabs from a
  script or an agent, with dry runs, never stealing focus unless asked.
- **Shortcuts**: `Ctrl+1…9` activate the Nth tab in the active workspace (pinned
  first; 9 = last); `Ctrl+Shift+1…9` switch workspace.
- **Manage page** (`chrome://sine-workspaces/content/manage/manage.html`):
  create / rename / reorder / delete workspaces, set icon + container + rules.

### Viewing a workspace

Firefox always needs a selected tab. While you view a workspace without one,
the page from the previous workspace stays selected and on screen. It keeps its
workspace, folder and position, and its row stays out of the list on view.

- Pick a row, use `Ctrl+1…9` or choose a search result to select a tab and end
  the view. Choosing the page still in front, or switching back, returns to
  its workspace.
- `Ctrl+T`, the plus button and external links open at the end of the workspace
  on view, in its default container. Links on the page itself stay with it.
- The address bar, reload and `Ctrl+W` act on the page in front. Closing it
  brings up its next loaded neighbor and keeps the view. If that workspace has
  no other loaded tab, a tab opens or is reused in the workspace on view.
- `Ctrl`, `Shift` or `Alt` with a click on a row, and Firefox's commands for
  several tabs, leave the hidden page alone. Adding rows to a selection
  selects one of them, which loads it.
- Restarting Firefox during a view restores the page and its own workspace.

### Editing workspaces in Firefox Settings

Right-click a workspace and choose **Workspace settings…**. Edit names in
place, click an icon to change it, and drag rows or use the arrows to change
the workspace order. The first workspace receives tabs from removed
workspaces. You can also change the tab count badge color here.

Open **Container & rules…** on a row to set the default container, add glob
or regex patterns and reorder them. A rule can inherit the default, force
no container or choose a different container. Paste a URL into the tester
to see the first matching workspace, container and rule in the draft.
**Cancel** or Escape discards that dialog’s edits. **Done** stages them.
Use **Save changes** on the list to apply the draft across windows or
**Reset** to discard it. The separate bulk editor remains available.

### Short names and sleeping tab icons

Right-click a tab and choose **Rename tab…**. Clear the name to show the
current page title again. Firefox session restore keeps the per-tab name.
**Find a tab** matches both names. The page title and URL are unchanged.

Tabs without an icon can reuse a PNG already present on a tab in the same
window, container and origin. Otherwise a colored initial (D for local
documents) fills the gap until Firefox supplies an icon. No icon service or
extra page load is required.

Run `node tests/tab-display.mjs` for the offline display checks.

### Branches and parking

Expand the vertical sidebar to see arrows and nested rows. Each level insets
the whole tab by 13 pixels, up to eight levels. Clicking the arrow folds or
expands a branch. A folded arrow shows the descendant count.

Drag one ordinary tab in the expanded vertical sidebar to move it and
its descendants together. Watch the outline or insertion line as you drag.

- **Middle of a row** outlines the target. Drop to become its first child.
  A folded target opens.
- **Upper or lower edge** shows a line where the branch will land. Use the
  edges of siblings to reorder them or join another branch. The gap below an
  expanded parent is the first child position. The gap after a folded parent
  skips its hidden descendants.
- **Outer gutter** to the left of the row in a left-to-right sidebar shows
  a full-width line. Drop to move to the top level, outside the enclosing
  branch or folder. Dropping at the end of the list also promotes a tab.

To create a native folder, Ctrl-click the tabs, right-click the selection
and choose Firefox’s new group command under **Add Tabs to Group** or
directly in the menu. Firefox still handles dragging multiple selected tabs,
native pins, split views, copies and tabs from other windows.

Right-click a parent and open **Branch** to collapse, expand, park, unload,
bookmark, move or close the entire branch. **Move to workspace** still moves
just the chosen tab or multi-selection. A URL rule that routes a child to
another workspace leaves the source branch and folder in place.

**Park branch** moves focus outside the branch if needed, folds it, then asks
Firefox to unload the parent and descendants. **Unload branch** leaves the
fold state alone. Branch unloading also keeps playing tabs loaded.
All Workspaces unload commands, including the script API, skip camera, mic
and screen capture sessions even when every track is paused.
Expanding a parked branch keeps its pages asleep. Selecting a result in
search reveals its folder and ancestors and opens that page.

### Workspace snapshots

Right-click the workspace chip and choose **Save workspace snapshot…** to
name a copy of that workspace in this window. Open **Workspace snapshots…**
from any chip to restore or delete a snapshot. **Restore copy** creates a
new workspace with the original icon, colour and default container. URL
rules stay with the original so the copy cannot compete for incoming links.

Snapshots save URLs, titles, order, containers, pins, super-pins, folders, nested tabs,
folds and the selected loaded tab. Background web pages open lazily. Firefox
internal pages outside the supported list and temporary URLs such as
`blob:` become blank tabs. If a required container is missing, restoration
stops before opening tabs. History, forms and cookies are outside the snapshot.

Snapshots are plain JSON under `<profile>/sine-workspaces-snapshots/`.
Treat the files as private browsing data, including any query strings in URLs.
They survive redeployment. Snapshot controls are disabled in private windows.

## Layout

```
firefox/sine-workspaces/
├── check.sh            # static validation (node --check, jq) — run before deploy
├── deploy.sh           # copy → profile sine-mods + register in mods.json
├── bin/ffws            # script-API CLI (see "Script API")
├── bin/setup-sine      # optional Linux profile setup used by --setup-sine
├── tests/              # native Firefox tests for the dedicated test profile
├── docs/images/        # README screenshots (synthetic demo tabs)
├── mod.entry.json      # the mods.json entry Sine reads to load this mod
└── mod/                # deployed payload → chrome/sine-mods/sine-workspaces/
    ├── sine-chrome.manifest   # registers chrome://sine-workspaces/content/
    ├── src/            # engine, tree, search, motion, ••• menu, snapshots, strip, preferences, routing and API
    ├── styles/         # base stylesheet, palettes, browser layouts and SVGs
    └── manage/         # manage page (html/js/css)
```

## Develop & deploy

Edit files under `mod/` in this repo. Run `./check.sh` here for static checks.
The optional native tests run with `python3 tests/run-firefox.py` on Linux.
They require Firefox's Sine autoconfig hook and the closed, non-default
profile `~/.mozilla/firefox/sine-workspaces-test` registered with that name.
Reserve this profile for tests. The runner replaces its tabs with synthetic
fixtures, changes its preferences and temporarily maps the repository modules
through a test loader. It opens normal and private test windows, checks
Settings, rule editing, pin grids, palettes, font switching, container styles,
split panes, fullscreen, tab filters, reading mode, nested tab drops, Live Tabs,
super-pins and their favicons, the ••• menu, switching motion, viewing workspaces without a tab
and a snapshot round trip, then restarts Firefox to check session and
appearance restore. Each run first deletes the session that the previous run
left in this profile. The runner gives up when Firefox reports no new check for
60 seconds, so a busy machine makes a run slower but doesn't fail it. When a
check simulates sound or sharing on a new tab, wait for the tab's first page
first. Firefox resets that state when the page arrives, even for `about:blank`.
The runner refuses to overwrite an existing loader. Keep personal profiles out of testing
and always specify a profile for `ffws` or `shoot.sh`.

### Manual deployment

Open `about:profiles` in the Firefox instance you want to update. Copy the
**Root Directory** of the target profile. For a built-in appearance, disable
Natsumi if present and keep Sine enabled. Close that Firefox instance before
running either command below from the repository root.

**First use in a fresh Linux profile.** Sine has a browser startup hook and
a separate loader in each profile. If the same Firefox installation already
runs Sine in another profile, open the new profile once and close it, then run

```sh
./firefox/sine-workspaces/deploy.sh --setup-sine "/absolute/path/to/your/firefox/profile"
```

This checks the startup hook in the Firefox installation identified by
`compatibility.ini`. It downloads the official [profile bootloader](https://github.com/sineorg/bootloader/releases/tag/v0.1.4)
and [Sine engine](https://github.com/CosmoCreeper/Sine/releases/tag/v2.3.3),
verifies their SHA-256 digests, installs them under `chrome/utils` and
`chrome/JS`, then deploys Workspaces. Existing loaders are never overwritten.
An empty `chrome/sine-mods` directory alone cannot load the mod. If Firefox
lacks the startup hook, follow the [Sine installation guide](https://github.com/sineorg/docs/blob/main/src/installation.md)
first. No other profile is needed as a source.

**Updates or profiles already running Sine** use the normal offline command

```sh
./firefox/sine-workspaces/deploy.sh "/absolute/path/to/your/firefox/profile"
```

The script runs the static checks, syncs the mod and updates its entry in
`mods.json`. It preserves `config/workspaces.json` and replaces any other local
edits inside the installed mod directory. Start that profile again to load
the updated browser hooks. If necessary, right-click the tab strip and choose
**Turn on Vertical Tabs**. Expand the sidebar and open
`about:preferences#workspaces`. The installer leaves Natsumi and other mods alone.
To return to your previous Natsumi setup, choose **Follow Firefox**,
re-enable Natsumi in Sine and restart Firefox.

## Script API (`bin/ffws`)

The mod watches a file mailbox in the profile
(`<profile>/sine-workspaces-ipc/`, no network socket). `bin/ffws` (Python,
stdlib only) talks to it and finds the running profile on its own
(`--profile DIR` / `$FFWS_PROFILE` to override).

For an unexpected browser exit on recent Arch Linux, start Firefox normally,
then run `./firefox/sine-workspaces/bin/ffws watch-exit` from the repo root.
Leave the terminal open. It prints the time and exit code or terminating
signal once, then stops. Ctrl+C stops only the watcher. It reads the mod’s
process ID and kernel status without requesting tab or call information.
This helps distinguish a signal from a normal exit path. It cannot retrieve
an earlier exit or identify the cause on its own.

```sh
ffws state --tree                 # workspaces → folders → tabs (ids, urls, containers)
ffws state                        # same as JSON — what an agent reads
ffws apply plan.json --dry-run    # validate + describe, change nothing
ffws apply plan.json              # run it (in the background)
ffws open URL… -w Work -c Personal --new-folder "Reading list" --color green
ffws ops                          # the op reference below
```

A plan is `{"ops": [...]}`, run in order. **Every op is validated first; if
any is invalid nothing changes.** Tab ids come from `state` and are valid for
the current browser session; a tab ref may be `{"id", "url"}` to fail on a
stale plan. Workspaces and containers take an id or a name; folders take a
group id, a unique label, or `"$name"` for one created earlier in the plan.

| op | fields | does |
|---|---|---|
| `open` | `urls` (str or `{url,title}`), `workspace?`, `container?`, `group?`, `newGroup?{label,color,ref}`, `load?` | open tabs, **unloaded** unless `load: true`; container defaults to the workspace's |
| `group` | `tabs`, `label`, `color?`, `workspace?`, `ref?` | new folder from tabs |
| `move` | `tabs`, `workspace?`, `group?` (null = out of folder), `position?: "end"` | move between workspaces / into folders / reorder |
| `close` / `unload` | `tabs` | close, or free memory keeping the tab |
| `container` | `tabs`, `container` | reopen in another container (loses history) |
| `editGroup` | `group`, `label?`, `color?`, `collapsed?` | |
| `ungroup` | `group` | dissolve the folder, tabs stay |
| `createWorkspace` | `name`, `icon?`, `container?`, `id?` | |

**Focus:** a request never selects a tab or switches workspace unless it sets
`"focus": true` (`--focus`) — then the last touched tab comes to the front.
So an agent can open 50 tabs while you keep working. Turn the mailbox off with
the pref `sine-workspaces.api.enabled = false`.

## How it plugs into Sine

- Scripts load from `chrome://sine/content/sine-workspaces/…` (Sine maps
  `chrome://sine/content/` → `sine-mods/`). Only the entry `workspaces.uc.mjs`
  is declared in `mods.json`; the helper modules are pulled in via its ES import
  graph.
- `"no-updates": true` keeps Sine's auto-updater from ever fetching/clobbering
  this local mod; `"origin": "store"` lets its scripts load.

## Optional macOS launcher

If Firefox opens a different profile after you quit, the workspace tabs can appear
to be gone. With the macOS Command Line Tools installed, use the same command
each time, including in any shortcut you create. Supply your actual app and
profile paths (see the Root Directory in `about:profiles`).

```sh
./bin/launch-macos.swift "/Applications/Firefox.app" "/absolute/path/to/profile"
```

This activates the matching Firefox instance or starts a separate instance
with an explicit profile. If another process has the profile lock open and
the requested app cannot be identified, the launcher stops. Add `--dry-run` before the two paths to
preview the decision. Enable **Open previous windows and tabs** in Firefox
for session restore. The launcher leaves the default profile and other windows
alone. It does not install Sine or recover deleted session files.

Run `bash tests/launch-macos.sh` on macOS to check argument handling with a
temporary fixture.
