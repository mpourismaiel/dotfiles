# Dotfiles

Most useful parts of my dotfiles, essentially stuff I use everyday and are heavily configured.

## Disclaimer

This repo is mostly managed and written with LLM. As it is my daily driver I haven't spent a lot of time testing or documenting everything comprehensively. but it works well for my needs and I'm sharing it as-is without guarantees. Things that shipped but I haven't confirmed in real use yet are listed in [`VERIFY.md`](VERIFY.md).

## The pill 👉 [`quickshell/pill`](quickshell/pill)

The most interesting part of this repo is the pill. Its a quickshell module that is compact enough not to be distracting and still packs enough information to be useful.

### Some of the screenshots

These are from August 2026, before I redesigned the bar and some of the panels, so what you get will look different.

|                                                                               |                                                                                     |
|-------------------------------------------------------------------------------|-------------------------------------------------------------------------------------|
| ![idle](./quickshell/screenshots/pill/images/pill-0-resting.png)              | ![idle-agenda](./quickshell/screenshots/pill/images/pill-2-resting-due.png)         |
| Idle                                                                          | Idle with pending agenda items                                                      |
| ![dashboard](./quickshell/screenshots/pill/images/pill-6-dashboard.png)       | ![notification-stack](./quickshell/screenshots/pill/images/pill-33-notif-stack.png) |
| Dashboard                                                                     | Notification stack                                                                  |
| ![calendar](./quickshell/screenshots/pill/images/pill-12-menu-calendar.png)   | ![finance](./quickshell/screenshots/pill/images/pill-13-menu-finance.png)           |
| Calendar menu                                                                 | Finance menu                                                                        |
| ![clipboard](./quickshell/screenshots/pill/images/pill-11-menu-clipboard.png) | ![tetris](./quickshell/screenshots/pill/images/pill-21-menu-tetris-share.png)       |
| Clipboard menu                                                                | Tetris                                                                              |
| ![emoji](./quickshell/screenshots/pill/images/pill-29-menu-emoji-search.png)  | ![summary](./quickshell/screenshots/pill/images/pill-30-menu-done.png)              |
| Emoji picker                                                                  | Work summary                                                                        |

### Features

Almost everything I was using from KDE is now packed in here. Its heavily interconnected with KDE so not really sure what its portability would be without KDE dependencies.

- Window actions (move to desktop, minimize, maximize, on top, and app actions)
- Network, volume, bluetooth, the usual suspects have their own menus
- Calendar connected through KDE online accounts + custom accounts to show events
- Org agenda (emacs feature)
- Finance menu (uses hledger)
- App launcher (connected to KDE and integrates all plasma plugins), with a calculator
- Notifications (it replaces plasma's notification daemon), with history and do not disturb
- Clipboard history and an emoji picker
- World clocks
- Screenshots with annotations, screen recording and a floating whiteboard
- Voice memos with local transcription (faster-whisper, optionally cleaned up by Claude)
- System updates: checks pacman, AUR and flatpak, and runs the pacman and flatpak ones from the pill (AUR opens a terminal)
- Disk manager, a separate window that shows what is eating the disk and helps clean it up
- Habit tracker that draws your habits as a jungle (needs my `habiq` CLI, which isn't in this repo)
- Work summary, from your git history and org agenda
- Settings for the AULA F75 Max keyboard (needs [AulaF75Driver](https://github.com/DonAsako/AulaF75Driver))
- Themes and colors
- Games: Tetris, Block Blast, Brick Breaker, Snake, Minesweeper and Chicken Invaders

Finance, org agenda and habits are off until you turn them on in settings. There is also a demo mode (`DEMO=true`) that shows fake data for most of the personal stuff, for screen recordings.

### Usage

There is an install script and also install docs, pass it to an LLM to set it up for you to make it easier.

I have added my own KDE shortcuts, you can import them to make using the pill faster.

- **Install:** [`quickshell/INSTALL.md`](quickshell/INSTALL.md) — one-command script for Arch, full dependency list, and what degrades off KDE.
- **Internals:** [`quickshell/pill/README.md`](quickshell/pill/README.md).
- **Screenshots and whiteboard:** [`quickshell/pill/CAPTURE.md`](quickshell/pill/CAPTURE.md).

### Emaqs

There's also [`quickshell/emaqs`](quickshell/emaqs/README.md), a small bottom-edge Emacs workspace pill — only useful if you live in Emacs. It integrates with agent-shell to report and ask permissions, allows changing workspaces and buffers. For a bit of mouse support.

## Firefox workspaces 👉 [`firefox/sine-workspaces`](firefox/sine-workspaces)

A [Sine](https://github.com/CosmoCreeper/Sine) mod that adds Sidebery-style workspaces to Firefox's own vertical tabs. Each workspace has its own pins, tabs and folders.

- Nested tabs, and parking a whole branch to unload it
- URL rules that send new tabs to a workspace and container
- Search across tabs, and workspace snapshots
- A few built-in looks, or just follow Firefox
- `ffws`, a small CLI so scripts and agents can list, open and organize tabs

Setup and everything else is in [its README](firefox/sine-workspaces/README.md).

## Everything else

Personal config, kept here mostly to sync it:

- **`zsh` / `starship`** — prompt + shell functions I use daily.
  - `zsh` config packs a few functions I use a lot:
    - `cdp` which allows navigating to projects by defining where projects live using `export project_dirs=(...)` (see [`zsh/extra_config.zsh.example`](zsh/extra_config.zsh.example)) and supports quickly calling `npm`, `make` and other sort of runner commands
- **`mpv`** — themed to match the pill. `scripts/shelf` is my own: a grid of your
  videos when mpv is idle, plus a menu of every keybinding. The rest is mostly other
  people's scripts: [uosc](https://github.com/tomasklaen/uosc) (UI),
  [thumbfast](https://github.com/po5/thumbfast) (hover thumbnails), and the
  [Eisa01/mpv-scripts](https://github.com/Eisa01/mpv-scripts) suite (history,
  bookmarks, copy/paste, undo). Originally assembled from a config repo I can
  no longer find — those three are the credit.
- **[`emacs`](emacs/README.md)** — my Emacs config, moved from Doom to vanilla. Has a bunch of cool stuff if you are interested:
  - `svg-header` multi line vscode style header which shows parent lines, buttons for quick actions and so on
  - `dashboard` shows workspaces and organizes agent-shell and ghostel buffers
  - customized theme (uses vscode's dobri theme)
  - `teamwork` allows managing teamwork.com workspaces through a buffer
  - `supermenu` a consult menu organizing workspace related buffers and more
  - `github-pr` manage your pr comments from emacs
  - `workspace-hud` a floating panel with info about the current workspace
  - `hledger` reports and quick add for plain text finance
  - and a few smaller stuff

## Final thoughts

Again, this is heavily written with LLM. Please be mindful of that if you decide to use any of the code here.
