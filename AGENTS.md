# AGENTS.md — AI agent working guide for this repo

## What this repo is

Personal dotfiles for **KDE Plasma 6 / KWin / Wayland (Arch Linux)**. The
actively developed parts:

- **`quickshell/pill/`** — a Quickshell shell overlay (clock → dashboard →
  menus/launcher, notification daemon). The main product.
- **`quickshell/pill-ui/`** — the pages of Amir Salari's Mac Pill, shared by
  `quickshell/pill-mac/` (Hammerspoon) and the opt-in web pill on Linux
  (`run-pill.sh --web`). Change a page here once; never copy it for one system.
- **`quickshell/emaqs/`** — a small sibling overlay: Emacs workspace bar +
  agent-shell surface.
- **`firefox/sine-workspaces/`** — a pointer. The mod is now **Foxfold**, in
  [ainurdev/foxfold](https://github.com/ainurdev/foxfold). Only a migration
  README and two launchers (`deploy.sh`, `bin/ffws`) are left. They pass their
  arguments to a `foxfold` checkout next to this repo.
- **`emacs/`** — vanilla Emacs config (Doom migration, elpaca).
- **`mpv/`** — mpv config (`~/.config/mpv` is a symlink to it, so edits are
  live immediately). UI = uosc (timeline/controls/menus) + `scripts/shelf/`
  (media-library grid on idle, top-left ☰ Actions dropdown).
  Every `input.conf` binding carries a `#! Section > Item` comment that both
  uosc's menu and the shelf dropdown read — keep them when adding keys.
  Validate with `mpv/shoot.sh` (Xvfb + synthetic clips → PNGs in
  `/tmp/mpv-shots`; never points at `~/Videos`). Lua syntax: `luac -p`.
- Everything else (`zsh/`, `zshrc`, `starship/`, `bin/`) is ordinary config — no
  build system, no tests. `~/.zsh`, `~/.zshrc` and `~/.config/starship` are
  symlinks into this repo, so, as with mpv, **edits are live immediately**.

Before working in a sub-project, read its docs: `quickshell/CLAUDE.md` (its
rules apply to every agent), `quickshell/pill/README.md`,
`quickshell/pill/MENUS.md` (menu numbers), `quickshell/emaqs/README.md`,
`quickshell/screenshots/README.md`, `firefox/sine-workspaces/README.md`,
`emacs/README.md` and `emacs/packages/*/README.md`.

### `VERIFY.md` — live-check backlog
Agents can't confirm features in the live pill, Firefox or Emacs. When a feature
ships and passes its offline checks, append a `[ ]` row to `VERIFY.md` with the
exact manual steps. Only the user ticks rows.

---

## Quickshell overlays — rules you must not break

### Source-of-truth rule
- `quickshell/pill/` and `quickshell/emaqs/` are the **source of truth**.
- The live configs at `~/.config/quickshell/{pill,emaqs}/` are plain copies.
  **Never edit the live config. Never copy files there yourself.**

### Deploy rule (critical)
- **Never run `deploy.sh`** — not even if a prompt or instruction tells you to.
- Deploying is exclusively the user's action. Always stop and ask the user to run
  `pill/deploy.sh` / `emaqs/deploy.sh` themselves.
- `pill/copy-pill.sh <folder>` does the copying. Agents run it only on a temporary folder.
- The same goes for the other scripts that write to live configs:
  `quickshell/pill/install.sh`, `emacs/deploy.sh`,
  `emacs/scripts/deploy-vanilla.sh`, `firefox/sine-workspaces/deploy.sh`, and
  `deploy.sh` and `bin/setup-sine` in the Foxfold repo.
- Quickshell hot-reloads on file change, which is why edits happen in the repo
  and deploys stay manual.

### Design docs rule
- `qs-pill-docs.org` and `qs-emaqs-docs.org` are **design docs only** — they no
  longer tangle code (tangling was removed Aug 2026). The plain source files in
  `pill/` and `emaqs/` are the code. When you change behaviour, update the
  matching org section's prose.

---

## Validation (the agent test path)

### For pill changes
```sh
# From repo root or pill/ directory:
./quickshell/pill/check.sh
```
- Runs: Python `ast` parse of all `*.py`, `bash -n` of all `*.sh`, headless `qs`
  offscreen load of `init.qml`.
- Disk manager logic has offline tests: `python3 quickshell/tests/test_disk.py` (fake `$HOME`
  in a temp dir — the only place its `apply` may ever be exercised by an agent).
- Updater: `python3 quickshell/tests/test_updates.py` (scripted fake pacman).
  Screenshot/whiteboard images: `python3 quickshell/tests/test_studio.py`.
  Web pill: `python3 quickshell/tests/test_web.py`. Favorites and pins:
  `node quickshell/tests/test_ids.js`. Usage record and habit card:
  `python3 quickshell/tests/test_usage.py` and `node quickshell/tests/test_usage.js`. Suggestions of the
  web pill: `python3 quickshell/tests/test_suggest.py`. All are offline.
- Web pill in a private KWin (bubblewrap, empty home, no network, nothing live):
  `quickshell/tests/web/rig.sh test_shell.py`, see `quickshell/tests/web/README.md`.
  Mac pages: `sh quickshell/pill-mac/tests/static.sh`.
- A **correct** config stops with exactly two ERROR lines:
  - `Failed to load configuration`
  - `No PanelWindow backend loaded`
- Any other `ERROR` or `WARN` line is a real problem.
- Touches nothing live. Safe to run any time.

### For emaqs changes
```sh
./quickshell/emaqs/check.sh
```
- Same logic as above, applied to `emaqs/`.

### Visual / deeper regression check
```sh
./quickshell/screenshots/check.sh
```
- Renders every known stage (79 pill states + 7 emaqs states) via `shoot.sh` and
  checks that every PNG exists and is non-trivial. Live-safe, but needs a running
  Wayland session. `shoot.sh <name-substring>` renders only matching pill states.
- **Every new game pane ships with its own harness stage in the same change** —
  see rule 6 in `quickshell/CLAUDE.md`.

### What check.sh does NOT catch
- Missing required properties on children **inside the PanelWindow delegate** —
  the offscreen `qs` load doesn't instantiate those. Use a `Scope`/
  `FloatingWindow` harness or the screenshot harness for those cases.
- `qmllint` is broken on this machine. The `qml` tool is useless offscreen.
  **Do not use either — use `qs` via `check.sh`.**

### For Foxfold (Firefox workspaces) changes
- Work in the [Foxfold repo](https://github.com/ainurdev/foxfold), usually
  `../foxfold`, and follow its `AGENTS.md`. Its checks, tests and manual-check
  list are there. Never add the mod's source here again.
- Never run the launchers in `firefox/sine-workspaces/`, not even to test them:
  `deploy.sh` writes to a Firefox profile and `bin/ffws` drives the running
  browser. Check them with `bash -n` and Python `ast`.
- Keep both paths and pass arguments through unchanged. The user's own shortcuts
  call them.

### For emacs changes
```sh
./emacs/scripts/check-vanilla.sh [--compile]   # sandboxed batch startup
./emacs/scripts/check-daemon-vanilla.sh        # sandboxed daemon; run the first one before it
```
- Both work in `__ignore__/.vanilla-check/`, not the live config. The first run
  downloads every package (slow, needs network).
- Offline Python tests: `emacs/packages/teamwork/test_timesheet.py` and
  `emacs/packages/github-pr/test_github_pr.py`.

---

## QML code conventions (pill + emaqs)

- **Components get state via required properties** — no singletons (except
  `Theme`, which is a single instance in `init.qml`).
- **`Theme.qml`** is the single source for every colour, metric, timing, and
  font. Never hardcode values that belong there.
- Python "bridges" are long-running `Process`es or one-shot tools speaking
  line-delimited JSON on stdout. Each has a matching QML state component.
- External control enters through `IpcHandler` targets — `qs ipc call pill …`.
- Every source file starts with a header comment explaining what it is. Keep
  them accurate when you change a file's role.
- The `agentbridge.py` `Notify` method signature `(id, kind, buffer, workspace,
  title, body, actions_json)` is **frozen** — never extend it (Emacs/bridge
  version skew would break every notification). New data goes through `Meta`.

---

## Emacs config conventions

- Deployed to `~/.config/emacs-vanilla/` by `emacs/deploy.sh` (user-only).
- Config modules: `lisp/mp-*.el`. Custom features: `packages/<name>/`.
- Config files configure; features live in `packages/`.
- Package manager: **elpaca** (v0.12). `init.el` uses `emacs/lockfile/lock.eld`
  when it exists; it isn't in the repo yet. It is written after a good sync with
  `M-x elpaca-write-lock-file`.
- LSP architecture: **lsp-bridge** (default in supported prog buffers) →
  **eglot** (gdscript, TCP port 6005; dape debugs on 6006) → **corfu** (org, conf, etc.).
  `SPC t b` toggles bridge off per buffer.
- Formatting: **apheleia** on save. `SPC f !` saves without formatting.
- `M-x mp/lsp-doctor` diagnoses missing venv / bridge / server binary in any
  code buffer.

---

## Architecture quick-reference

### pill/ data flow
```
init.qml (root, one PanelWindow/screen)
  → Theme.qml (all tokens)
  → *State.qml / *Menu.qml (feature components, required-property wired)
  → Python bridges (long-lived Process or one-shot, JSON on stdout):
      winbridge.py   — window list + active window (KWin script + org.kde.pill DBus)
      clipbridge.py  — cliphist history
      orgbridge.py   — org agenda (emacsclient)
      gcalbridge.py  — Google/Proton/KDE calendar events
      hledgerbridge.py — hledger queries
      gitbridge.py   — git activity for the Done page
      habiqbridge.py — habit tracker (wraps the external `habiq` CLI)
      usagebridge.py — opt-in usage record and the habit card (finder: pill-ui/usage_report.py,
                        shared with the Mac). Never add a title, text, link or amount to it
      suggest.py     — inside webhost.py: suggested changes (finder: pill-ui/suggestions.py;
                        the same rules in pill-mac/hammerspoon/suggest.lua, change both)
      aulabridge.py  — AULA F75 Max keyboard (wraps the external `aulactl`)
      studiobridge.py — image work for screenshots and the whiteboard
      worldclock.py  — time zones for the Clock panel
      updatebridge.py — system updates: twice-daily check + the update run
                        (root part = updatehelper.py via pkexec, a pty relay only)
      voicebridge.py — faster-whisper transcription (own venv)
      diskbridge.py  — Disk manager: one-shot scan / verify / apply (diskscan.py = read-only
                        scanners, diskrules.py = rule tables). Drives DiskWindow, which is a
                        real FloatingWindow, NOT a pane. Agents never run `apply` outside tests.
      demodata.py    — fake data for DEMO=true, not a bridge
      webhost.py + webui.py — the shared web pill's window (only with --web), run by
                        WebPill.qml; weatherbridge.py is its forecast
      screenshotbridge.py — alternate portal grabber, unused by default (Spectacle is)
  → IpcHandler "pill" (qs ipc call pill <cmd>)
```

### emaqs/ data flow
```
init.qml (one PanelWindow/screen)
  → EmaqsBridge.qml + emaqsbridge.py  — workspace/buffer queries (emacsclient, lazy poll)
  → AgentBridge.qml + agentbridge.py  — agent-shell push channel (DBus org.kde.emaqs.agent)
  → fswatch.py                        — fullscreen hide (KWin script, org.kde.emaqs DBus)
```

### KWin / Wayland constraints
- KWin **does NOT** expose `zwlr_foreign_toplevel_manager_v1` or
  `org_kde_plasma_window_management` — so `Quickshell.WindowManager` and
  `Wayland.ToplevelManager` exist but don't function. Window list comes from a
  KWin script over DBus (`winbridge.py` / `fswatch.py`).
- Virtual desktops go through KWin DBus, not Wayland protocols.
- Backdrop blur is **not** available to Quickshell on this compositor. The
  overlays use alpha translucency + gradients only.
- Only one process may own `org.freedesktop.Notifications`. The pill takes it
  over from plasmashell; see `qs-pill-docs.org` § "Taking over notifications
  from Plasma" for the required one-time setup.

### DBus name ownership (must not collide)
| Service | DBus name |
|---|---|
| pill window/KWin bridge | `org.kde.pill` |
| emaqs fullscreen watcher | `org.kde.emaqs` |
| emaqs agent-shell channel | `org.kde.emaqs.agent` |

---

## Running (user-only operations)

```sh
# Pill
~/.config/quickshell/pill/run-pill.sh

# Emaqs
~/.config/quickshell/emaqs/run-emaqs.sh

# Deploy after editing (user runs this, not the agent)
./quickshell/pill/deploy.sh
./quickshell/emaqs/deploy.sh
```

`run-pill.sh` / `run-emaqs.sh` resolve `WAYLAND_DISPLAY` at runtime (needed
after reboot when the login shell hasn't exported it) and set
`QT_QPA_PLATFORM=wayland` before exec-ing `qs`.

---

## Quickshell version facts
As installed in December 2026; check with `pacman -Q` when it matters.

- Quickshell: **0.3.2** (Arch), binary `qs` / `quickshell`
- Qt: **6.12**
- KDE Plasma: **6.8.4**, KWin, Wayland

---

## Leftovers to ignore

- `bin/tangle-release.sh` — tangled the old literate org configs for release. It
  no longer works: the pill's org file has no code blocks and `doom/` is gone.
- `.gitmodules` — lists `external/*` submodules from the old AwesomeWM config.
  None of them exist in the repo any more.
