# sine-workspaces

A [Sine](https://github.com/CosmoCreeper/Sine) mod that adds **Sidebery-style
workspaces** to Firefox's native vertical tabs. Click a chip above the pinned
tabs to switch workspaces. Each workspace has its own pins, tabs and folders.

Built for the Natsumi + Sine setup. Design A: this mod is the **sole owner of
tab visibility** (no Sidebery running alongside it).

## Features

- **Workspace switcher** above pinned tabs, with a navigation bar fallback.
  Switching reuses the chips and reads membership once for the whole window.
- **Hide/show engine** over native tabs (`tab.hidden`) — tags every tab with its
  workspace via `SessionStore` custom values, so membership survives restarts.
- **Switching** returns to the last selected tab if it is loaded, then tries
  the nearest loaded tab in that workspace. An empty or fully unloaded
  workspace gets one fresh tab. Explicit clicks and tab shortcuts can still
  load a discarded page.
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

### Branches and parking

Expand the vertical sidebar to see indentation and arrows. Clicking the
arrow folds or expands a branch. A folded arrow shows the descendant count.
Right-click a parent and open **Branch** to collapse, expand, park, unload,
bookmark, move or close the entire branch. **Move to workspace** still moves
just the chosen tab or multi-selection. A URL rule that routes a child to
another workspace leaves the source branch and folder in place.

**Park branch** moves focus outside the branch if needed, folds it, then asks
Firefox to unload the parent and descendants. **Unload branch** leaves the
fold state alone. Audio, sharing and pages Firefox protects can stay loaded.
Expanding a parked branch keeps its pages asleep. Selecting a result in
search reveals its folder and ancestors and opens that page.

### Workspace snapshots

Right-click the workspace chip and choose **Save workspace snapshot…** to
name a copy of that workspace in this window. Open **Workspace snapshots…**
from any chip to restore or delete a snapshot. **Restore copy** creates a
new workspace with the original icon, colour and default container. URL
rules stay with the original so the copy cannot compete for incoming links.

Snapshots save URLs, titles, order, containers, pins, folders, nested tabs,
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
├── tests/              # native Firefox tests for the dedicated test profile
├── mod.entry.json      # the mods.json entry Sine reads to load this mod
└── mod/                # deployed payload → chrome/sine-mods/sine-workspaces/
    ├── sine-chrome.manifest   # registers chrome://sine-workspaces/content/
    ├── src/            # engine, tree, search, snapshots, strip, routing and API
    ├── styles/workspaces.css
    └── manage/         # manage page (html/js/css)
```

## Develop & deploy

Edit files under `mod/` in this repo. Run `./check.sh` here for static checks.
The optional native tests run with `python3 tests/run-firefox.py` on Linux.
They require Firefox's Sine autoconfig hook and the closed, non-default
profile `~/.mozilla/firefox/sine-workspaces-test` registered with that name.
Reserve this profile for tests. The runner replaces its tabs with synthetic
fixtures, changes its preferences and temporarily maps the repository modules
through a test loader. It opens normal and private test windows, checks a
snapshot round trip, then restarts Firefox to check session restore. It
refuses to overwrite an existing loader. Keep personal profiles out of testing
and always specify a profile for `ffws` or `shoot.sh`.

### Manual deployment

Open `about:profiles` in the Firefox instance you want to update. Copy the
**Root Directory** of the profile in use. Sine must already be installed
there. Close that Firefox instance, then run this from the repository root,
replacing the quoted path with the directory you copied.

```sh
./firefox/sine-workspaces/deploy.sh "/absolute/path/to/your/firefox/profile"
```

The script runs the static checks, syncs the mod and updates its entry in
`mods.json`. It preserves `config/workspaces.json` and replaces any other local
edits inside the installed mod directory. Start that profile again to load
the updated browser hooks.

## Script API (`bin/ffws`)

The mod watches a file mailbox in the profile
(`<profile>/sine-workspaces-ipc/`, no network socket). `bin/ffws` (Python,
stdlib only) talks to it and finds the running profile on its own
(`--profile DIR` / `$FFWS_PROFILE` to override).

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
