# Working on Pill

Pill is a Hammerspoon panel around the MacBook camera. Installing, updating or removing it for someone: follow [INSTALL.md](INSTALL.md) instead.

The pages live in [`../pill-ui`](../pill-ui/README.md), which the Linux Pill draws too. **A change there changes both.** Everything only a Mac needs stays here. The rules in `quickshell/CLAUDE.md` about `qs`, `check.sh` and `deploy.sh` do not apply to this folder. Never run `install.sh` on someone's Mac without asking. `sh tests/install.sh` tries it in a temporary home.

- Personal settings and names live only in `hammerspoon/local.lua` and `hammerspoon/private/`, both ignored by Git. This repository is public: no real names, accounts or messages in code, samples or pictures.
- Words used here are defined in [GLOSSARY.md](GLOSSARY.md). Which test to run, and what each covers: [tests/README.md](tests/README.md).
- An edit shows only after a reload, and each reload empties mail and Apple calendars until they sync again. A `connector` keeps its last events, saved in `pill.workEvents`. Look at pages with `tests/layout.sh shot` first, and reload once at the end. Then run `sh tests/seen.sh`: a page can answer while its window is missing or blank.
- Call `hs` with `</dev/null`, or it waits for input forever. Tests get this from `tests/lib.sh`.
- Files ending in `.js` and `.css`, the fonts and `ui.json` are in `../pill-ui`. The two pages only a Mac shows, `overlay.html` and `desktopbar.html`, are in `hammerspoon`.
- `init.lua` owns the window and actions, `ui.lua` reads `../pill-ui` and works out where the bar goes, `bars.lua` the rules for switching themes and bars, `dock.js` the bars, `objects.js` the bars drawn as one object through the notch, `hang.lua` the part of those under the notch, `pill.js` the pages, `tokens.css` theme variables, `looks.css` theme details, `overlay.*` the change strip and alerts.
- To add a theme: a line in `looks` in `themes.js` (name, detail, category, characters, what it does, clue), a colour block in `tokens.css`, a mark in `motion.css`, and `Scenes.add(id, {back, egg})` in `worlds.js` or `anime.js` with its details in `worlds.css`. An object theme also needs a line in `objectLooks` in `themes.js`, its bar in `objects` and `edges` in `objects.js`, and its materials in `parts` (bar) and `stuff` (page) in `forge.js`. `relics.js` draws its page. Add the id to `worldLooks` if its picture needs a clear strip under each page.
- To add a bar: an entry in `bars` in `themes.js` (sizes, read by `ui.lua`, the Linux host and the layout test), its closed and open form in `dock.js`, a sketch in `barSketch` and its styles in `bars.css`.
- To add an object bar: the same entry, with `scale` and `hang` as explained in `themes.js` and an open form only if it has one, and its art in `objects` in `objects.js`. `deep`, `under` and `moving` are what hangs below. That part is drawn in a canvas that lets clicks through, because a web view blocks them even where it is clear.
- Motion is short and belongs to the control being touched. Pictures are drawn on canvases inside the page, or in the small area around the notch. Never anywhere else. The one thing that moves untouched is what hangs from an object bar: a short swing or a blink every eleven seconds, and on power the bar itself for a moment every nine. `scenes.js` owns the only animation loop: draw from the state it passes, and start no other timers.
- All scripts join into one page in the order of `ui.json`, so a top-level name must be unique across files.
- A word or a button that only fits a Mac goes in `words`, `can` or `shown` in `host.js`. `tests/untrusted.js` fails when a Linux page speaks of a Mac.
- Code that asks a server follows [CODING_STANDARDS.md](CODING_STANDARDS.md).
