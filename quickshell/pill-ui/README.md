# Pill pages

The pages, bars, themes and fonts of the Pill, made by Amir Salari for the [Mac Pill](../pill-mac) and drawn by two hosts:

| | Mac | Linux |
| --- | --- | --- |
| Window and system | Hammerspoon, `pill-mac/hammerspoon/init.lua` | WebKitGTK, `pill/webhost.py`, with the data from Quickshell in `pill/WebPill.qml` |
| Reads this folder | `pill-mac/hammerspoon/ui.lua` | `pill/webui.py` |

There is one copy of everything here. Neither host keeps its own.

- `ui.json` lists the scripts and styles in order, the size of each page and the hover times. Windows asks for less when it has less to show (`fit`), so its size there is the most it may have. Next to `apps` a host sends `appKeys`, an id for each pin in the same order, since two apps can share a name. All scripts join into one page, so a top-level name must be unique across files.
- `host.js` holds what differs between the two: words, and what a computer cannot do. The host puts `HOST` in front of the scripts.
- `bars` in `themes.js` holds the sizes of every bar. The sums that place them are in `ui.lua` and `webui.py`; `geometry.json` holds both to the same answers.
- A screen without a camera has `camera: 0`. The page then has `data-camera="none"`, and its rules are at the end of `bars.css`.
- `accounts.js` also runs on a Mac as a script of its own. Only the part named in `ui.json` joins the page.
- A name from outside is text, never HTML. The rules are in [CODING_STANDARDS.md](../pill-mac/CODING_STANDARDS.md).

How to add a theme or a bar is in [pill-mac/AGENTS.md](../pill-mac/AGENTS.md). Test with `sh ../pill-mac/tests/static.sh` and `../tests/test_web.py`, and see the pages in a private KWin with `../tests/web/rig.sh`.

The code and drawings are under the [MIT licence](LICENSE). The fonts keep their own: see [fonts](fonts/README.md).
