#!/usr/bin/env python3
"""Offline tests for the web Pill on Linux: what a page may ask, where bars go, the page itself.

Needs only Python. The window itself is tested in tests/web/."""
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import unittest
from contextlib import redirect_stdout
from io import StringIO

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.realpath(__file__))
sys.path.insert(0, os.path.join(HERE, "../pill"))
import weatherbridge  # noqa: E402
import webui  # noqa: E402

ui = webui.Ui()


def ask(action, value=True, **more):
    return webui.allowed({"action": action, "value": value, **more})


class Messages(unittest.TestCase):
    def test_good(self):
        for action, value in [("open", "calendar"), ("used", "Memos"), ("launchPath", "a.desktop"), ("connect", {"do": "join", "name": "Café \"5G\" <b>", "password": "p"}),
                              ("join", {"link": "https://meet.example.com/a?b=c"}), ("space", 2), ("window", 41), ("brightness", .5), ("volume", -5),
                              ("dismiss", {"ids": ["1", 2]}), ("dismiss", {"scope": "All"}), ("save", [{"title": "x"}]), ("journal", {"memos": []}),
                              ("windowAction", {"id": 4, "verb": "move", "destination": 2}), ("focusMode", {"kind": "quiet", "minutes": 25}),
                              ("clip", {"do": "copy", "id": "7"}), ("favorite", {"id": "odd name (é) & co", "on": False}), ("pinApp", {"id": "a.b", "on": True}),
                              ("favoriteMove", {"id": "a", "by": -4}), ("appAction", {"id": "a", "action": "new-window"}), ("native", "games"), ("fit", {"w": 669, "h": 288}), ("city", "3"), ("calendarView", {"day": "2026-01-02", "from": "2026-01-01", "to": "2026-02-01"})]:
            self.assertIsNotNone(ask(action, value), action)
        self.assertEqual(ask("quick", "sound", control=40), ("quick", "sound", 40))
        self.assertEqual(ask("quick", "sound", control="mute"), ("quick", "sound", "mute"))

    def test_bad(self):
        for action, value in [("eval", "1"), ("used", None), ("used", {"title": "x"}), ("used", "x" * 21), ("run", "ls"), ("native", "terminal"), ("connect", {"do": "exec", "name": "x"}), ("connect", {"do": "join", "name": 5}),
                              ("connect", {"do": "join", "name": "x" * 201}), ("join", {"link": "file:///etc/passwd"}), ("join", {"link": "javascript:alert(1)"}),
                              ("join", {"link": "https://a.example/\nb"}), ("join", {"link": "https://user@a.example/"}), ("join", {"link": "https://a.example/' ; ls"}), ("space", 0), ("space", True), ("space", "1"), ("window", -1),
                              ("windowAction", {"id": 1, "verb": "close"}), ("brightness", 2), ("volume", 1000), ("region", [[1, 2, 3]]), ("region", "x"), ("fit", {"w": 669}), ("fit", {"w": "1", "h": 300}), ("fit", {"w": 9e9, "h": 300}),
                              ("save", {"a": 1}), ("journal", []), ("journal", "x"), ("journal", {"a": "x" * 4_000_001}), ("dismiss", {"ids": [None]}),
                              ("launchPath", ""), ("launchPath", "a\0b"), ("favorite", "a"), ("favorite", {"id": "a"}), ("favorite", {"id": "a", "on": 1}), ("favorite", {"id": "", "on": True}),
                              ("pinApp", {"id": ["a"], "on": True}), ("pinApp", {"id": "x" * 301, "on": True}), ("favoriteMove", {"id": "a", "by": "1"}), ("favoriteMove", {"id": "a", "by": .5}),
                              ("appAction", {"id": "a"}), ("appAction", {"id": "a", "action": ""}), ("appAction", "a"), ("textCopy", 5), ("org", {"action": "delete", "ws": "a", "pos": 1}), ("calendarView", {"day": "today", "from": "x", "to": "y"}), ("open", None)]:
            self.assertIsNone(ask(action, value), (action, value))
        for whole in (None, 7, "open", [], {}, {"action": None}, {"action": ["open"]}):
            self.assertIsNone(webui.allowed(whole))
        self.assertIsNone(ask("open", "home", control=5))
        self.assertIsNone(ask("quick", "sound", control="boom"))

    def test_unknown_keys_are_left_out(self):
        self.assertEqual(ask("connect", {"do": "leave", "command": "x"})[1], {"do": "leave"})

    def test_passwords_stay_whole(self):
        self.assertEqual(ask("connect", {"do": "join", "name": "n", "password": " $(x) '\" "})[1]["password"], " $(x) '\" ")


class Pages(unittest.TestCase):
    def test_geometry(self):
        cases = json.loads(ui.read("geometry.json"))
        self.assertGreater(len(cases), 150)
        for c in cases:
            g = ui.geometry(c["page"], c["bar"], c["look"], c["screen"], c["height"], c["camera"], c.get("fit"))
            if "room" in c:
                self.assertEqual([g["room"]["w"], g["room"]["h"]], c["room"], c)
            d, p = g.get("dock") or {}, g.get("panel") or {}
            got = [g["width"], g["height"], g["shift"], d.get("w"), d.get("h"), d.get("x"), p.get("w"), p.get("h")]
            for a, b in zip([x for x in got if x is not None], c["is"], strict=True):
                self.assertAlmostEqual(a, b, 1, c)

    def test_page(self):
        page = ui.page('cat"><script>', "NONCE", {"platform": "</script>"})
        self.assertIn('data-theme="editorial"', page)
        self.assertEqual(page.count("</script>"), 1)
        self.assertEqual(page.count("<script"), 1)
        self.assertIn("script-src 'nonce-NONCE'", page)
        self.assertIn("default-src 'none'", page)
        self.assertNotIn("unsafe-eval", page)
        self.assertNotRegex(page, r"@[\w-]+\.woff2")
        self.assertNotIn("ObjC.import", page)

    def test_calls_are_functions_of_the_page(self):
        page = ui.page("editorial", "n")
        for name in webui.CALLS:
            self.assertRegex(page, r"function " + name + r"\(", name)

    def test_tiles_and_icons(self):
        page = ui.page("editorial", "n")
        for name, action, value, *glyph in webui.HOST["tiles"]:
            self.assertIsNotNone(ask(action, value) or action == "toolOpen" or None, name)
            self.assertRegex(page, r"\b" + (glyph or [name])[0] + r'\s*:\s*"M', name)

    def test_one_tools_page(self):
        """Every tool of the pages has its tile, and all rows fit. There is no second list to find them in."""
        opens = {value for _, action, value, *_ in webui.HOST["tiles"] if action == "toolOpen"}
        self.assertEqual(opens, set(webui.HOST["tools"]))
        self.assertEqual(ui.sizes["menu"], [470, 446])  # five rows
        mac = re.search(r"const toolTiles=HOST.tiles\|\|(\[[\s\S]*?\]\]);", ui.read("dock.js"))[1]
        tools = json.loads(re.search(r"const tools=HOST.tools\|\|(\[.*?\]);", ui.read("tools.js"))[1])
        self.assertEqual({t[2] for t in json.loads(mac) if t[1] == "toolOpen"}, set(tools))
        self.assertEqual((len(json.loads(mac)) + 3) // 4, 6)  # the rows that ui.json has room for
        self.assertNotIn("Toolbox", ui.page("editorial", "x"))

    def test_linux_words(self):
        """No page on Linux names something that only a Mac has. The Mac's own pages are left out."""
        words = re.search(r"\n  linux:\{([\s\S]*?)\n\}\[", ui.read("host.js"))[1]
        self.assertNotRegex(words, r"macOS|Hammerspoon|Spotlight|Finder|brew")


class Themes(unittest.TestCase):
    def test_rules(self):
        p = webui.Picked(ui, {"look": "nope", "theme": 5, "open": ["x"], "closed": "line"})
        self.assertEqual((p.look, p.theme, p.open, p.closed), ("editorial", "own", "capsules", "line"))
        self.assertTrue(p.act("look", "swordsman"))
        self.assertEqual((p.open, p.closed), ("sword", "sword"))
        self.assertTrue(p.act("look", "cat"))
        self.assertEqual((p.open, p.closed), ("capsules", "line"))
        self.assertFalse(p.act("look", "../x"))
        self.assertFalse(p.act("layout", "nope"))
        self.assertEqual(webui.Picked(ui, p.saved()).saved(), p.saved())


class Weather(unittest.TestCase):
    """The bridge with a made-up service in place of the network."""

    def setUp(self):
        self.asked, self.now = [], 1000
        self.w = weatherbridge.Weather(self.get, lambda: self.now)

    def get(self, url, **query):
        self.asked.append((url, query))
        if url == weatherbridge.SEARCH:
            return {"results": [{"name": "Lisbon", "latitude": 1, "longitude": 2, "timezone": "America/Other"},
                                {"name": "Lisbon", "latitude": 38.72, "longitude": -9.14, "timezone": "Europe/Lisbon", "country": "Portugal", "country_code": "PT"},
                                {"name": "Broken"}]}
        return self.reply

    reply = {"current": {"time": "2026-01-01T10:00", "temperature_2m": 12}, "daily": {"time": ["2026-01-01"]}, "timezone": "Europe/Lisbon"}

    def send(self, **line):
        out = StringIO()
        with redirect_stdout(out):
            self.w.line(line)
        return [json.loads(text) for text in out.getvalue().splitlines()]

    def test_time_zone(self):
        said = self.send(action="weather", value="Europe/Lisbon")
        self.assertEqual(said[0]["data"]["city"], "Lisbon")
        self.assertEqual(self.asked[1][1]["latitude"], "38.720")
        self.assertEqual(self.send(action="weather", value="Europe/Lisbon"), [], "a fresh forecast is not asked again")
        self.now += 901
        type(self).reply, good = None, self.reply
        self.addCleanup(setattr, type(self), "reply", good)
        data = self.send(action="weather", value="Europe/Lisbon")[0]["data"]
        self.assertTrue(data["offline"] and data["report"], "offline keeps the last forecast")

    def test_city(self):
        self.assertEqual(self.send(action="city", value=1), [], "nothing was found yet")
        names = self.send(action="findCity", value="Lisbon")[0]["data"]["names"]
        self.assertEqual(names[1], "Lisbon, Portugal PT")
        self.assertEqual(len(names), 2)
        saved, shown = self.send(action="city", value=2)
        self.assertEqual(saved["city"]["name"], "Lisbon")
        self.assertTrue(shown["data"]["manual"])
        self.assertEqual(self.send(action="city", value="auto")[0], {"city": None})
        self.assertEqual(self.send(city={"name": "x", "latitude": 400, "longitude": 0}), [])
        self.assertIsNone(self.w.picked)


class Launching(unittest.TestCase):
    """run-pill.sh with a pretend qs, and copy-pill.sh into a temporary folder."""

    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.dir = temp.name
        self.pill = os.path.join(HERE, "../pill")

    def run_pill(self, *args, **env):
        os.makedirs(self.dir + "/bin", exist_ok=True)
        with open(self.dir + "/bin/qs", "w") as f:
            f.write('#!/bin/sh\nprintf "%s|" "${PILL_UI-unset}" "$@"\n')
        os.chmod(self.dir + "/bin/qs", 0o755)
        env = {"PATH": self.dir + "/bin:/usr/bin", "HOME": self.dir, "XDG_RUNTIME_DIR": self.dir, "WAYLAND_DISPLAY": "wayland-none", **env}
        out = subprocess.run(["sh", self.pill + "/run-pill.sh", *args], env=env, capture_output=True, text=True, check=True).stdout.split("|")[:-1]
        self.assertEqual(out[1], "-p")
        self.assertTrue(out[2].endswith("/init.qml"))
        return out[0], out[3:]

    def test_run_pill(self):
        self.assertEqual(self.run_pill(), ("unset", []))
        self.assertEqual(self.run_pill("--verbose", "a b", "--web"), ("unset", ["--verbose", "a b", "--web"]), "other arguments still go to qs")
        self.assertEqual(self.run_pill("--web", "--verbose"), ("web", ["--verbose"]))
        self.assertEqual(self.run_pill(PILL_UI="web"), ("web", []))
        self.assertEqual(self.run_pill("--native", PILL_UI="web"), ("native", []))

    def copy(self, *more):
        return subprocess.run(["sh", self.pill + "/copy-pill.sh", self.dir + "/q/pill", *more], capture_output=True, text=True, check=True).stdout

    def test_copy(self):
        self.copy("--no-shortcuts")
        have = set(os.listdir(self.dir + "/q/pill"))
        self.assertLess({"init.qml", "WebPill.qml", "webhost.py", "webui.py", "weatherbridge.py", "run-pill.sh"}, have)
        self.assertFalse(have & {"deploy.sh", "install.sh", "check.sh", "copy-pill.sh", "kde-shortcuts.kksrc", "README.md"})
        self.assertEqual(self.copy(), "copied: kde-shortcuts.kksrc\n1 file(s) copied\n")
        self.assertEqual(self.copy(), "0 file(s) copied\n", "nothing changed, so the running pill does not reload")
        code = "import sys; sys.path.insert(0, sys.argv[1]); import webui; print(len(webui.Ui().page('editorial', 'n')))"
        size = subprocess.run([sys.executable, "-B", "-c", code, self.dir + "/q/pill"], capture_output=True, text=True, check=True).stdout
        self.assertGreater(int(size), 500_000, "the copy finds its own pages")
        self.assertTrue(os.path.exists(self.dir + "/q/pill-ui/LICENSE"))
        self.assertTrue(any(n.endswith("-license") for n in os.listdir(self.dir + "/q/pill-ui/fonts")))
        with open(self.dir + "/q/pill/old.qml", "w"):
            pass
        self.assertIn("old.qml", self.copy())

    def fixture(self):
        """A repo of its own, so that a test may break it."""
        for name in ("pill", "pill-ui"):
            shutil.copytree(os.path.join(HERE, "..", name), self.dir + "/repo/" + name, ignore=shutil.ignore_patterns("__pycache__"))
        self.pill = self.dir + "/repo/pill"
        os.mkdir(self.dir + "/bin")

    def fake(self, tool, when, then):
        """A cp or mv that does `then` for the file `when` and works for the others."""
        with open(self.dir + "/bin/" + tool, "w") as f:
            f.write('#!/bin/sh\ncase "$*" in *%s*) %s ;; esac\nexec /usr/bin/%s "$@"\n' % (when, then, tool))
        os.chmod(self.dir + "/bin/" + tool, 0o755)

    def run_copy(self, dest=None):
        return subprocess.run(["sh", self.pill + "/copy-pill.sh", dest or self.dir + "/q/pill"], capture_output=True, text=True,
                              env={"PATH": self.dir + "/bin:/usr/bin", "HOME": self.dir}, cwd=self.dir)

    def broken_copy(self, dest=None):
        run = self.run_copy(dest)
        self.assertNotEqual(run.returncode, 0)
        self.assertIn("copy-pill.sh: ", run.stderr)
        self.assertNotIn("file(s) copied", run.stdout)
        return run

    def tree(self):
        out = {}
        for root, _, names in os.walk(self.dir + "/q"):
            for name in names:
                with open(os.path.join(root, name), "rb") as f:
                    out[os.path.relpath(os.path.join(root, name), self.dir + "/q")] = f.read()
        return out

    def edit(self, name):
        with open(self.dir + "/repo/" + name, "a") as f:
            f.write("\n")

    def test_copy_fails(self):
        self.fixture()
        self.copy()
        before = self.tree()
        half = 'for to; do :; done; printf half > "$to"; echo "disk full" >&2; exit 1'
        for tool, name, then in (("cp", "pill/Theme.qml", half), ("cp", "pill-ui/ui.json", half), ("mv", "pill/Theme.qml", "exit 1"), ("mv", "pill-ui/ui.json", "exit 1")):
            with self.subTest(tool=tool, name=name):
                self.edit(name)
                self.fake(tool, os.path.basename(name), then)
                run = self.broken_copy()
                self.assertNotIn(os.path.basename(name), run.stdout)
                self.assertEqual(self.tree(), before, "the old files are whole and no temporary file is left")
                os.remove(self.dir + "/bin/" + tool)
                self.assertIn("1 file(s) copied", self.copy(), "the next run repairs it")
                before = self.tree()

    def test_copy_stops_at_first_failure(self):
        self.fixture()
        self.fake("cp", "ui.json", "exit 1")
        self.broken_copy()
        self.assertEqual(os.listdir(self.dir + "/q/pill"), [], "the pages go first, so the pill itself is not touched")

    def test_copy_interrupted(self):
        self.fixture()
        self.copy()
        before = self.tree()
        self.edit("pill/Theme.qml")
        self.fake("cp", "Theme.qml", "kill -TERM $PPID; exit 0")
        self.assertEqual(self.run_copy().returncode, 143)
        self.assertEqual(self.tree(), before)

    def test_copy_keeps_other_files(self):
        self.fixture()
        self.copy()
        with open(self.dir + "/q/pill/Theme.qml.new", "w") as f:
            f.write("mine")
        self.edit("pill/Theme.qml")
        self.copy()
        self.assertEqual(self.tree()["pill/Theme.qml.new"], b"mine")

    def test_copy_to_a_relative_folder(self):
        self.fixture()
        self.assertEqual(self.run_copy("q/pill").returncode, 0)
        self.assertLess({"pill/init.qml", "pill-ui/ui.json"}, set(self.tree()))

    def test_copy_needs_the_pages(self):
        self.fixture()
        self.copy()
        before = self.tree()
        self.edit("pill/Theme.qml")
        with open(self.dir + "/repo/pill-ui/ui.json") as f:
            script = json.load(f)["scripts"][0] + ".js"
        for name in ("ui.json", script, "LICENSE", ""):
            with self.subTest(missing=name or "the whole folder"):
                there = os.path.normpath(self.dir + "/repo/pill-ui/" + name)
                os.rename(there, self.dir + "/away")
                self.assertIn("nothing was copied", self.broken_copy().stderr)
                self.assertEqual(self.tree(), before)
                self.broken_copy(self.dir + "/new/pill")
                self.assertFalse(os.path.exists(self.dir + "/new"))
                os.rename(self.dir + "/away", there)


if __name__ == "__main__":
    unittest.main()
