#!/usr/bin/env python3
"""Offline tests for the web Pill on Linux: what a page may ask, where bars go, the page itself.

Needs only Python. The window itself is tested in tests/web/."""
import json
import os
import re
import sys
import unittest

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.realpath(__file__))
sys.path.insert(0, os.path.join(HERE, "../pill"))
import webui  # noqa: E402

ui = webui.Ui()


def ask(action, value=True, **more):
    return webui.allowed({"action": action, "value": value, **more})


class Messages(unittest.TestCase):
    def test_good(self):
        for action, value in [("open", "calendar"), ("launchPath", "a.desktop"), ("connect", {"do": "join", "name": "Café \"5G\" <b>", "password": "p"}),
                              ("join", {"link": "https://meet.example.com/a?b=c"}), ("space", 2), ("window", 41), ("brightness", .5), ("volume", -5),
                              ("dismiss", {"ids": ["1", 2]}), ("dismiss", {"scope": "All"}), ("save", [{"title": "x"}]), ("journal", {"memos": []}),
                              ("windowAction", {"id": 4, "verb": "move", "destination": 2}), ("focusMode", {"kind": "quiet", "minutes": 25}),
                              ("clip", {"do": "copy", "id": "7"}), ("native", "games"), ("city", "3"), ("calendarView", {"day": "2026-01-02", "from": "2026-01-01", "to": "2026-02-01"})]:
            self.assertIsNotNone(ask(action, value), action)
        self.assertEqual(ask("quick", "sound", control=40), ("quick", "sound", 40))
        self.assertEqual(ask("quick", "sound", control="mute"), ("quick", "sound", "mute"))

    def test_bad(self):
        for action, value in [("eval", "1"), ("run", "ls"), ("native", "terminal"), ("connect", {"do": "exec", "name": "x"}), ("connect", {"do": "join", "name": 5}),
                              ("connect", {"do": "join", "name": "x" * 201}), ("join", {"link": "file:///etc/passwd"}), ("join", {"link": "javascript:alert(1)"}),
                              ("join", {"link": "https://a.example/\nb"}), ("join", {"link": "https://user@a.example/"}), ("join", {"link": "https://a.example/' ; ls"}), ("space", 0), ("space", True), ("space", "1"), ("window", -1),
                              ("windowAction", {"id": 1, "verb": "close"}), ("brightness", 2), ("volume", 1000), ("region", [[1, 2, 3]]), ("region", "x"),
                              ("save", {"a": 1}), ("journal", []), ("journal", "x"), ("journal", {"a": "x" * 4_000_001}), ("dismiss", {"ids": [None]}),
                              ("launchPath", ""), ("launchPath", "a\0b"), ("textCopy", 5), ("org", {"action": "delete", "ws": "a", "pos": 1}), ("calendarView", {"day": "today", "from": "x", "to": "y"}), ("open", None)]:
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
            g = ui.geometry(c["page"], c["bar"], c["look"], c["screen"], c["height"], c["camera"])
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


if __name__ == "__main__":
    unittest.main()
