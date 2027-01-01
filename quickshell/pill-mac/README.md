# Mac Pill

A pill for the MacBook notch. It sits on both sides of the camera with the time and the next thing, and opens into a clock, agenda, calendar, inbox, tray, launcher, clipboard and more.

It was inspired by the [Quickshell pill](../pill) in this repo and borrows its idea, its timing and the look of one theme. The code is separate: Lua and a local WebKit page in [Hammerspoon](https://www.hammerspoon.org/). **It runs on macOS only and does not run in Quickshell.** It is made for a Mac with a notch. On a display without one the gap in the middle closes.

![Six closed bars around the notch: an iron sword, a light blade, a black hole, a racing car, a katana with lightning and a koobideh skewer](images/bars.webp)

## What you get

- **18 bars** — the shape around the notch, closed and open. Ten are one object that goes into the notch on the left and comes out on the right.
- **29 themes** — type, shape, material and pictures for every page. Many react to your day: battery, alerts, tasks, the next meeting.
- **Pages** — clock and cities, agenda, calendar (Gregorian and Jalali), finance, inbox, windows and desktops, weather, launcher, emoji, clipboard history, habits, games, suggestions that fit how you use it, screenshots, recording, voice notes and a report of your Git work.
- **Deck** — a card at the bottom of the screen with every desktop and what is open on it.

![Four object themes: calendar on worn iron, agenda over a black hole, clock on a light blade, tray on a grill](images/objects.webp)

![Four other themes: Editorial, Cyberpunk 2077, Aquarium and Orbit](images/themes.webp)

The pictures come from the layout test, with made-up data.

## Install

You need a Mac and Hammerspoon in Applications (`brew install --cask hammerspoon`).

```sh
git clone https://github.com/mpourismaiel/dotfiles.git
cd dotfiles/quickshell/pill-mac
cp -n hammerspoon/local.example.lua hammerspoon/local.lua
./install.sh
open -a Hammerspoon
```

`install.sh` makes one link, `~/.hammerspoon/init.lua`, to this folder, so keep the checkout in place. It never overwrites anything. If you already have an `init.lua` it stops, and you add this line to yours instead, with your own path:

```lua
dofile(os.getenv("HOME") .. "/dotfiles/quickshell/pill-mac/hammerspoon/init.lua")
```

Press **⌃⌥⌘P** to open it and **⌃⌥⌘Space** for the launcher. Pick a theme and a bar in **Tools → Appearance**.

[INSTALL.md](INSTALL.md) has the permissions, checks and removal, written so that an agent can follow it. [GUIDE.md](GUIDE.md) explains every page and setting.

## Private by default

Mail, calendars, clipboard history, the usage record and Emacs are off until you turn them on in `hammerspoon/local.lua`, which Git ignores. What it stores stays on your Mac, unencrypted. The network is used for the weather (Open-Meteo, city coordinates only) and for accounts or tools you set up yourself.

## Working on it

`sh tests/static.sh` and `sh tests/layout.sh` need no Hammerspoon and touch nothing live. [tests/README.md](tests/README.md) lists the rest, and [AGENTS.md](AGENTS.md) says where things are.

## Licences

The code and drawings in this folder are under the [MIT licence](LICENSE). The fonts keep their own, the SIL Open Font License: see [fonts](../pill-ui/fonts/README.md). The names of films, series, games and brands belong to their owners. This is fan work, and none of them has any part in it.
