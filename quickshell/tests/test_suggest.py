#!/usr/bin/env python3
"""Offline tests for ../pill/suggest.py: when the card of a suggestion comes, what an answer
does, and the theme or bar for a part of the day. A pretend clock and host, the real rules
for themes and bars. The finder itself is tested in ../pill-mac/tests/suggestions.py."""
import copy
import datetime
import json
import os
import re
import sys
import unittest

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.realpath(__file__))
sys.path.insert(0, os.path.join(HERE, "../pill"))
import suggest  # noqa: E402
import webui  # noqa: E402

D = datetime.datetime
ui = webui.Ui()
UPDATES = {"id": "tools:Updates", "kind": "tools", "name": "Updates", "before": "Calendar", "title": "Updates first in Tools", "why": "because"}
TRAY = {"id": "dock:tray", "kind": "dock", "name": "tray", "before": "inbox", "title": "Tray closer to the middle", "why": "because"}
NIGHT = {"id": "look:evening:ink", "kind": "look", "part": "evening", "value": "ink", "title": "Ink in the evening", "why": "because"}


class Host:
    def __init__(self, test):
        self.test = test
        self.picked = webui.Picked(ui, {"look": "orbit", "theme": "sky", "open": "capsules", "closed": "island"})
        self.up, self.asked, self.saves, self.state = False, [], 0, None

    def has(self):
        return {"tiles": webui.HOST["tiles"]}

    def find(self, state, done):
        self.test.runs += 1
        self.state = copy.deepcopy(state)
        done(copy.deepcopy(self.test.found))

    def ask(self, title, why):
        self.up = True
        self.asked.append(title)

    def unask(self):
        self.up = False

    def changed(self):
        self.saves += 1


class Base(unittest.TestCase):
    def setUp(self):
        self.now, self.found, self.runs = D(2026, 12, 28, 11).timestamp(), [UPDATES, TRAY], 0
        self.host = Host(self)
        self.start({})
        self.say()

    def start(self, saved=None):
        # As web.json gives it back.
        self.s = suggest.Suggest(self.host, json.loads(json.dumps(self.s.kept if saved is None else saved)), lambda: self.now)

    def say(self, on=True, here=True, blocked=False):
        self.s.hear({"on": on, "here": here, "blocked": blocked})

    def at(self, day, hour):
        self.now = D(2026, 12, day, hour).timestamp()

    def quiet(self, why):
        n = len(self.host.asked)
        self.s.tick()
        self.s.tick()
        self.assertEqual(len(self.host.asked), n, why)

    def card(self, title, draw=True):
        n = len(self.host.asked)
        self.s.tick()
        self.assertEqual(self.host.asked[n:], [title])
        if draw:
            self.s.act("shown")

    def bars(self):
        p = self.host.picked
        return p.look, p.theme, p.open, p.closed


class Card(Base):
    def test_waits(self):
        self.say(on=False)
        self.quiet("no usage record")
        self.assertEqual((self.runs, self.s.page()["record"], self.s.page()["next"]), (0, False, None))
        self.at(28, 8)
        self.say(here=False)
        self.quiet("before 09:00")
        self.assertEqual(self.runs, 0)
        self.at(28, 9)
        self.quiet("nobody there")
        self.assertEqual(self.runs, 1, "the search does not wait")
        self.assertEqual((self.host.state["changes"], self.host.state["gone"]), ([], []))
        self.say(blocked=True)
        self.quiet("private, quiet or in a meeting")
        self.assertIsNone(self.s.page(private=True)["next"])
        self.say()
        self.card("Updates first in Tools")
        self.quiet("one at a time")

    def test_counts_only_when_drawn(self):
        self.card("Updates first in Tools", draw=False)
        self.assertEqual(self.s.kept["card"], {})
        self.quiet("asked once")
        self.say(blocked=True)
        self.assertFalse(self.host.up)
        self.say()
        self.card("Updates first in Tools")

    def test_comes_back(self):
        self.card("Updates first in Tools")
        self.say(blocked=True)
        self.assertFalse(self.host.up, "taken down at once")
        self.say()
        self.card("Updates first in Tools")
        self.start()
        self.say()
        self.quiet("not twice on one day, also after a restart")
        self.at(29, 3)
        self.quiet("03:00 is still that day")
        self.at(29, 10)
        self.card("Updates first in Tools")
        self.s.act("closed")
        self.quiet("closed is no answer, but it is enough for today")
        self.assertEqual(self.s.page()["next"]["id"], "tools:Updates")
        self.at(30, 10)
        self.card("Updates first in Tools")

    def test_try_no_undo_off(self):
        self.card("Updates first in Tools")
        self.s.act("no", "dock:tray")
        self.assertEqual((self.s.kept["gone"], self.s.kept["made"]), ([], []), "an answer to something else")
        self.s.act("try", "tools:Updates")
        self.assertFalse(self.host.up)
        self.assertEqual([c["id"] for c in self.s.page()["changes"]], ["tools:Updates"])
        self.quiet("one a day")
        self.at(29, 10)
        self.card("Tray closer to the middle")
        self.s.act("no")
        self.at(30, 10)
        self.quiet("refused: it never returns")
        self.assertEqual(self.host.state["gone"], ["dock:tray"])
        self.s.act("undo", "tools:Updates")
        self.s.act("undo", "tools:Updates")
        self.s.act("undo", "what")
        self.assertEqual((self.s.kept["made"], self.s.kept["gone"]), ([], ["dock:tray", "tools:Updates"]))
        self.at(31, 10)
        self.quiet("undone: it never returns")
        self.start({"made": [UPDATES]})
        self.say()
        self.card("Tray closer to the middle")
        self.s.act("off")
        self.assertFalse(self.host.up)
        self.assertEqual((self.s.page()["on"], self.s.page()["next"], len(self.s.page()["changes"])), (False, None, 1))
        runs = self.runs
        self.now += 86400
        self.quiet("off")
        self.assertEqual(self.runs, runs)
        self.say(on=False)
        self.s.act("undo", "tools:Updates")
        self.assertEqual(self.s.kept["made"], [], "Undo works without the record too")

    def test_failed_search_and_odd_file(self):
        self.found = None
        self.quiet("failed")
        self.assertEqual(self.runs, 1)
        for odd in (None, [], "x", {"made": "x", "gone": 5, "off": "yes", "found": []}, {"made": [None, "x", {"id": 4}]}):
            self.s = suggest.Suggest(self.host, odd, lambda: self.now)
            self.assertEqual((self.s.kept["made"], self.s.kept["gone"], self.s.kept["off"]), ([], [], False))


class PartOfTheDay(Base):
    NOW = ("orbit", "sky", "capsules", "island")
    INK = ("ink", "own", "ink", "ink")

    def made(self, *changes):
        self.host.picked = webui.Picked(ui, {"look": "orbit", "theme": "sky", "open": "capsules", "closed": "island"})
        self.start({"made": list(changes), "card": {"day": "2026-12-28", "answered": "2026-12-28"}})
        self.found = []
        self.say()

    def is_(self, day, hour, want, why):
        self.at(day, hour)
        self.s.tick()
        self.s.tick()
        self.assertEqual(self.bars(), want, why)

    def test_comes_and_goes(self):
        self.made(NIGHT)
        self.is_(28, 17, self.NOW, "not before 18:00")
        self.is_(28, 18, self.INK, "with the bars of that theme")
        self.start()
        self.is_(29, 5, self.INK, "until 06:00, also after a restart")
        self.is_(29, 6, self.NOW, "and back")

    def test_your_own_choice_wins(self):
        self.made(NIGHT)
        self.is_(28, 18, self.INK, "on")
        self.host.picked.act("look", "watch")
        self.is_(28, 20, ("watch", "own", "capsules", "island"), "stays")
        self.is_(29, 6, ("watch", "own", "capsules", "island"), "nothing to take back")
        self.is_(29, 18, self.INK, "the next evening again")
        self.host.picked.act("closedBar", "line")
        self.is_(30, 6, ("watch", "own", "capsules", "line"), "a bar changed by hand stays")

    def test_try_and_undo_work_at_once(self):
        self.at(28, 20)
        self.made()
        self.found = [NIGHT]
        self.s.kept["card"] = {}
        self.card("Ink in the evening")
        self.s.act("try")
        self.assertEqual(self.bars(), self.INK)
        self.s.act("undo", NIGHT["id"])
        self.assertEqual(self.bars(), self.NOW)

    def test_bar_and_names_that_are_gone(self):
        bar = {"id": "bar:evening:line", "kind": "bar", "part": "evening", "value": "line"}
        self.made(bar, NIGHT)
        self.is_(28, 18, ("ink", "own", "line", "line"), "both")
        self.is_(29, 6, self.NOW, "both back")
        self.made({**bar, "value": "gone"}, {**NIGHT, "value": "gone"})
        self.is_(28, 18, self.NOW, "unknown names do nothing")


class Agreement(unittest.TestCase):
    """What the pages, the Mac, QML and the helper must agree on."""

    def read(self, name):
        with open(os.path.join(HERE, "..", name), encoding="utf-8") as f:
            return f.read()

    def test_every_tile_is_known(self):
        """A tile that the finder can suggest is one that the record can tell apart."""
        known = [tuple(t[1:3]) for t in webui.HOST["tiles"]]
        self.assertEqual(len(known), len(set(known)))
        self.assertLessEqual({t[1] for t in webui.HOST["tiles"]}, {"open", "toolOpen", "native"})
        self.assertEqual(ui.look_names["orbit"], "Orbit")

    def test_page_messages(self):
        ask = lambda a, v: webui.allowed({"action": a, "value": v})  # noqa: E731
        self.assertEqual(ask("suggest", {"do": "undo", "id": "tools:Updates", "x": 1})[1], {"do": "undo", "id": "tools:Updates"})
        self.assertEqual(ask("viewed", "calendar:persian")[1], "calendar:persian")
        for bad in ("try", {"do": "run"}, {"do": "try", "id": 5}, {"do": "try", "id": "x" * 81}):
            self.assertIsNone(ask("suggest", bad))
        self.assertIsNone(ask("viewed", {"a": 1}))

    def test_wiring(self):
        qml, host = self.read("pill/WebPill.qml"), self.read("pill/webhost.py")
        for event in ("ask", "asked"):
            self.assertIn('case "%s":' % event, qml)
            self.assertIn('say("%s"' % event, host)
        self.assertEqual(set(re.findall(r'(?:answer: |end\()"(\w+)"', qml)), {"shown", "closed", "try", "no"})
        self.assertIn("suggest: said.suggest", qml)
        self.assertIn("openShelf", webui.CALLS)
        self.assertIn("root.web.asking", self.read("pill/init.qml"))

    def test_same_hours_as_on_a_mac(self):
        mac = self.read("pill-mac/hammerspoon/suggest.lua")
        self.assertIn("local DAY_STARTS=%d" % suggest.usage_report.DAY_STARTS, mac)
        self.assertIn('h<12 and "morning" or h<18 and "afternoon"', mac)
        self.assertEqual([p[0:2] for p in suggest.suggestions.PARTS], [("morning", 6), ("afternoon", 12), ("evening", 18)])


if __name__ == "__main__":
    unittest.main()
