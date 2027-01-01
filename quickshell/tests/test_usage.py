#!/usr/bin/env python3
"""Offline tests for ../pill/usagebridge.py: what it writes, when it stops, and when the
habit card comes. A pretend clock, a temporary folder and a made-up gdbus; no desktop.
What may reach it at all is in test_usage.js."""
import datetime
import json
import os
import re
import signal
import stat
import subprocess
import sys
import tempfile
import time
import unittest

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.realpath(__file__))
sys.path.insert(0, os.path.join(HERE, "../pill"))
import usagebridge  # noqa: E402

D = datetime.datetime


class Base(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.dir = os.path.join(folder.name, "usage")
        self.now, self.said, self.found, self.runs = D(2026, 12, 28, 11).timestamp(), [], [], 0
        self.start()

    def search(self):
        self.runs += 1
        if isinstance(self.found, Exception):
            raise self.found
        return self.found

    def start(self):
        self.b = usagebridge.Bridge(self.dir, self.said.append, lambda: self.now, self.search)

    def hear(self, **said):
        self.b.hear({k.rstrip("_"): v for k, v in said.items()})

    def go(self, seconds):
        """Time passes, with a look every STEP seconds as in the real loop."""
        end = self.now + seconds
        while self.now < end:
            self.now = min(end, self.now + usagebridge.STEP)
            self.b.tick()

    def rows(self, kind="app"):
        try:
            with open(self.b.record.path, encoding="utf-8") as f:
                return [r for r in map(json.loads, f) if kind in r]
        except FileNotFoundError:
            return []

    def stays(self):
        return [(r["app"], r["seconds"]) for r in self.rows()]


class Apps(Base):
    def test_switching(self):
        start = self.now
        self.hear(app="Editor")
        self.go(60)
        self.hear(app="Browser")
        self.now += 1
        self.hear(app="Editor")  # too short to count
        self.go(30)
        self.hear(app="")
        self.go(60)
        self.assertEqual(self.stays(), [("Editor", 60), ("Editor", 30)])
        self.assertEqual(self.rows()[0], {"at": int(start) + 60, "app": "Editor", "seconds": 60})

    def test_idle_time_never_counts(self):
        self.hear(app="Editor")
        self.go(1000)                       # the last key
        self.go(300)
        self.hear(idle=True)                # KWin says so 300 s later
        self.go(5000)
        self.assertEqual(sum(s for _, s in self.stays()), 1000)
        self.hear(idle=False)
        self.go(20)
        self.hear(app="Browser")
        self.assertEqual(self.stays()[-1], ("Editor", 20))

    def test_idle_right_after_a_switch(self):
        self.hear(app="Editor")
        self.go(10)
        self.hear(app="Browser")            # it came to the front by itself
        self.go(200)
        self.hear(idle=True)
        self.assertEqual(self.stays(), [("Editor", 10)])

    def test_long_stay_is_written_in_pieces(self):
        self.hear(app="Editor")
        self.go(3600)
        before = sum(s for _, s in self.stays())
        self.assertGreaterEqual(before, 2700, "a crash loses ten minutes at most")
        self.b.record.close()
        self.assertEqual(sum(s for _, s in self.stays()), 3600)
        ends = [(r["at"] - r["seconds"], r["at"]) for r in self.rows()]
        self.assertTrue(all(a[1] == b[0] for a, b in zip(ends, ends[1:])), "no gap and no overlap")

    def test_lock(self):
        self.hear(app="Editor")
        self.go(60)
        self.b.record.set(locked=True)
        self.hear(app="Browser")            # something opens behind the lock
        self.go(600)
        self.assertEqual(self.stays(), [("Editor", 60)])
        self.b.record.set(locked=False)
        self.go(30)
        self.b.record.close()
        self.assertEqual(self.stays()[1:], [("Browser", 30)])

    def test_call_counts_without_keys(self):
        self.hear(app="Meeting", mic=True)
        self.go(300)
        self.hear(idle=True)
        self.go(1500)
        self.hear(mic=False)
        self.go(900)
        self.assertEqual(sum(s for _, s in self.stays()), 1800)
        self.hear(mic=True)                 # a new call while still idle
        self.go(60)
        self.b.record.set(locked=True)
        self.assertEqual(sum(s for _, s in self.stays()), 1860)

    def test_sleep_and_clock_change(self):
        self.hear(app="Editor")
        self.go(60)
        self.now += 7 * 3600                # the lid was closed
        self.b.tick()
        self.go(30)
        self.hear(app="Browser")
        self.assertEqual(self.stays(), [("Editor", 60), ("Editor", 30)])
        self.now -= 3600
        self.hear(app="Editor")
        self.assertEqual(len(self.stays()), 2)
        self.assertTrue(all(s > 0 for _, s in self.stays()))


class Pill(Base):
    def test_pages(self):
        self.hear(page="agenda", from_="web")
        self.now += 20
        self.hear(page="home", from_="screen-2")    # the other monitor has its own
        self.now += 5
        self.hear(page="agenda", from_="web")
        self.hear(page="idle", from_="web")
        self.now += 5
        self.hear(page="", from_="screen-2")
        self.assertEqual([(r["page"], r["seconds"]) for r in self.rows("page")], [("agenda", 25), ("home", 10)])

    def test_controls_and_tasks(self):
        self.hear(action="quick", detail="sound")
        self.hear(action="launchPath")
        self.hear(task="done", kind="task", due=-2)
        self.hear(task="add", kind="finance")
        self.assertEqual([{k: v for k, v in r.items() if k != "at"} for r in self.rows("action") + self.rows("task")],
                         [{"action": "quick", "detail": "sound"}, {"action": "launchPath"}, {"task": "done", "kind": "task", "due": -2}, {"task": "add", "kind": "finance"}])

    def test_views(self):
        self.hear(action="viewed", detail="calendar:persian")
        self.hear(action="viewed", detail="calendar:gregorian-and-more")
        self.hear(action="tool", detail="a word that is too long")
        self.assertEqual([r.get("detail") for r in self.rows("action")], ["calendar:persian", "calendar:gregorian-and-more", None])

    def test_nothing_else_is_written(self):
        """A mistake in the shell may send more. It is left out, whatever it is."""
        for said in [{"action": "quick", "detail": "https://SECRET"}, {"action": "quick", "detail": "SECRET " * 9}, {"action": "quick", "detail": {"title": "SECRET"}},
                     {"action": "SECRET/x"}, {"action": ["SECRET"]}, {"page": "SECRET\n"}, {"page": "agenda", "title": "SECRET"}, {"task": "SECRET", "kind": "task"},
                     {"task": "done", "kind": "SECRET"}, {"task": "done", "kind": "task", "due": "SECRET", "title": "SECRET", "amount": 5}, {"title": "SECRET"}, {"app": {"title": "SECRET"}}]:
            self.b.hear(said)
            self.now += 5
        self.b.record.close()
        with open(self.b.record.path, encoding="utf-8") as f:
            text = f.read()
        self.assertNotIn("SECRET", text)
        self.assertNotIn("amount", text)
        self.assertLessEqual({k for line in text.splitlines() for k in json.loads(line)}, {"at", "app", "seconds", "page", "action", "detail", "task", "kind", "due"})

    def test_files(self):
        self.hear(action="pin")
        self.assertEqual(stat.S_IMODE(os.stat(self.dir).st_mode), 0o700)
        self.assertEqual(stat.S_IMODE(os.stat(self.b.record.path).st_mode), 0o600)
        with open(self.b.record.path, "a", encoding="utf-8") as f:
            f.write(" " * usagebridge.FULL + "\n")
        self.hear(action="pin")
        self.assertEqual(len(self.rows("action")), 1)
        self.assertEqual(sorted(os.listdir(self.dir)), ["usage.jsonl", "usage.jsonl.20261228-110000"])
        self.assertEqual(len([r for r in usagebridge.usage_report.read(self.dir) if "action" in r]), 2, "the finder reads both")


HABITS = [("late", "Stop by midnight", "why late"), ("breaks", "Take a break", "w"), ("chat", "Check chat", "w"), ("busy", "No meetings", "w"), ("start", "Start by 10:00", "w")]


class Card(Base):
    def setUp(self):
        super().setUp()
        self.found = HABITS[:1]
        self.free()

    def free(self):
        self.hear(names=["Read every day"], blocked=False, away=False)

    def cards(self):
        got = [s["card"] for s in self.said if "card" in s]
        self.said.clear()
        return got

    def quiet(self, why):
        self.go(60)
        self.assertEqual(self.cards(), [], why)

    def card(self, title):
        self.go(30)
        got = self.cards()
        self.assertEqual([c["title"] for c in got], [title])
        self.hear(shown=True)
        return got[0]

    def day(self, n=1):
        self.now += n * 86400

    def test_waits_for_someone(self):
        self.hear(away=True)
        self.quiet("nobody there")
        self.assertEqual(self.runs, 1, "the search does not wait")
        self.hear(away=False, blocked=True)
        self.quiet("private, quiet, a meeting or a share")
        self.hear(blocked=False, mic=True)
        self.quiet("in a call")
        self.hear(mic=False)
        self.b.record.set(locked=True)
        self.quiet("locked")
        self.b.record.set(locked=False)
        self.assertEqual((self.b.habits.kept["card"], self.b.habits.kept["said"]), ({}, []), "nothing shown, nothing marked")
        self.assertEqual(self.card("Stop by midnight")["text"], "why late")

    def test_tells_when_a_suggestion_may_ask(self):
        """It waits for the same things as a habit, and for a habit card."""
        told = lambda: [s["here"] for s in self.said if "here" in s][-1:]  # noqa: E731
        self.assertEqual(told(), [True])
        for state in ({"mic": True}, {"idle": True}, {"away": True}):
            self.hear(**state)
            self.assertEqual(told(), [False], state)
            self.hear(**{k: False for k in state})
            self.assertEqual(told(), [True])
        self.go(30)
        self.assertEqual(told(), [False], "a habit card is up")
        self.hear(shown=True)
        self.hear(answered=True)
        self.assertEqual(told(), [True])

    def test_waits_until_the_habits_are_known(self):
        self.start()
        self.hear(blocked=False, away=False)
        self.quiet("habiq has not answered yet")
        self.hear(names=["stop by MIDNIGHT"])
        self.quiet("it exists already")
        self.hear(names=[])
        self.card("Stop by midnight")

    def test_counts_only_when_drawn(self):
        self.go(30)
        self.assertEqual(len(self.cards()), 1)
        self.quiet("sent once; the deck shows it when it can")
        self.assertEqual(self.b.habits.kept["card"], {})
        self.hear(answered=True)            # the deck was hidden before it was on top
        self.assertEqual(self.b.habits.kept["said"], [])
        self.start()                        # the pill was started again
        self.free()
        self.card("Stop by midnight")

    def test_stays_until_answered(self):
        self.card("Stop by midnight")
        self.quiet("one card at a time")
        self.day()
        self.quiet("still there the next day")
        self.hear(answered=True)
        self.day()
        self.quiet("answered, so never again")
        self.assertEqual([h["id"] for h in self.b.habits.list()], ["late"], "the page keeps it")

    def test_comes_back_after_a_restart_the_next_day(self):
        self.card("Stop by midnight")
        self.start()
        self.free()
        self.quiet("not twice a day")
        self.now = D(2026, 12, 29, 1).timestamp()
        self.quiet("01:00 is the same day")
        self.now = D(2026, 12, 29, 10).timestamp()
        self.card("Stop by midnight")

    def test_private_mode_takes_it_down_and_it_returns(self):
        self.card("Stop by midnight")
        self.hear(blocked=True)
        self.assertIn({"drop": True}, self.said)
        self.quiet("hidden")
        self.hear(blocked=False)
        self.card("Stop by midnight")
        self.quiet("once")

    def test_three_at_a_time(self):
        self.found = HABITS
        self.go(30)
        self.assertEqual(self.cards(), [{"title": "3 habits to look at", "text": "Stop by midnight · Take a break · Check chat"}])
        self.hear(shown=True)
        self.hear(answered=True)
        self.quiet("the others wait for another day")
        self.day()
        self.card("2 habits to look at")

    def test_dismiss(self):
        self.card("Stop by midnight")
        self.hear(dismiss="late")
        self.assertIn({"drop": True}, self.said)
        self.assertIn({"hints": []}, self.said)
        self.said.clear()
        self.start()
        self.free()
        self.day()
        self.quiet("dismissed for good")
        self.assertEqual(self.b.habits.list(), [])
        self.hear(dismiss="no such thing")
        self.assertEqual(self.b.habits.kept["gone"], ["late"])

    def test_one_search_a_day(self):
        self.go(60)
        self.assertEqual(self.runs, 1)
        self.now = D(2026, 12, 30, 8, 50).timestamp()
        self.go(60)
        self.assertEqual(self.runs, 1, "not before 09:00")
        self.found = ValueError("odd line")
        self.go(600)
        self.assertEqual(self.runs, 2)
        self.assertEqual(len(self.b.habits.list()), 1, "a failed search changes nothing")

    def test_odd_file(self):
        for text in ("", "[]", '{"said": 5, "found": [], "gone": ["late"]}'):
            with open(self.b.habits.path, "w", encoding="utf-8") as f:
                f.write(text)
            self.start()
            self.assertEqual(self.b.habits.kept["said"], [])
        self.assertEqual(self.b.habits.kept["gone"], ["late"])

    def test_found_in_its_own_record(self):
        """From the rows to the card with the real finder: six evenings past midnight."""
        now = self.now
        for n in range(6, 0, -1):
            self.now = (D(2026, 12, 28, 23) - datetime.timedelta(days=n)).timestamp()
            self.start()
            self.hear(app="Editor")
            self.go(2 * 3600)
            self.b.record.close()
        self.now, self.said = now, []
        self.b = usagebridge.Bridge(self.dir, self.said.append, lambda: self.now)
        self.free()
        self.go(30)
        self.assertIn("late", [h["id"] for s in self.said for h in s.get("hints", [])])
        self.assertTrue(self.cards())


class Shell(unittest.TestCase):
    """What the QML and the scripts must agree on with the bridge."""

    def read(self, name):
        with open(os.path.join(HERE, "..", name), encoding="utf-8") as f:
            return f.read()

    def test_off_by_default_and_local(self):
        self.assertIn("property bool usageRecord: false", self.read("pill/init.qml"))
        self.assertIn("enabled: settings.habitsEnabled && settings.usageRecord", self.read("pill/init.qml"))
        self.assertRegex(self.read("pill/UsageState.qml"), r"running: root\.on\b")
        self.assertNotRegex(self.read("pill/usagebridge.py"), r"import (socket|urllib|http|requests)|from (urllib|http)")

    def test_same_idle_time(self):
        self.assertEqual([int(n) for n in re.findall(r"\n        timeout: (\d+)", self.read("pill/UsageState.qml"))], [usagebridge.AWAY, 60])

    def test_the_title_is_not_read(self):
        part = re.search(r"UsageState \{[\s\S]*?\n    \}\n", self.read("pill/init.qml"))[0]
        self.assertNotIn(".title", part.replace("c.title", ""))


class Process(unittest.TestCase):
    """The real process, with a gdbus that says what it is told."""

    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.dir = folder.name
        os.mkfifo(self.dir + "/lock")
        with open(self.dir + "/gdbus", "w", encoding="utf-8") as f:
            f.write(f'#!/bin/sh\nif [ "$1" = call ]; then echo "(false,)"; else exec cat "{self.dir}/lock"; fi\n')
        os.chmod(self.dir + "/gdbus", 0o755)
        self.p = subprocess.Popen([sys.executable, os.path.join(HERE, "../pill/usagebridge.py"), self.dir + "/usage"], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                  stderr=subprocess.PIPE, env={**os.environ, "PATH": self.dir + os.pathsep + os.environ["PATH"]})
        self.addCleanup(lambda: [s.close() for s in (self.p.stdin, self.p.stdout, self.p.stderr)])
        self.addCleanup(self.p.wait)
        self.addCleanup(self.p.kill)
        self.lock = open(self.dir + "/lock", "w", encoding="utf-8")
        self.addCleanup(self.lock.close)

    def say(self, **line):
        self.p.stdin.write(json.dumps(line).encode() + b"\n")
        self.p.stdin.flush()

    def rows(self):
        with open(self.dir + "/usage/usage.jsonl", encoding="utf-8") as f:
            return [json.loads(line) for line in f]

    def test_lock_and_end(self):
        self.say(app="Editor")
        time.sleep(3.2)
        self.lock.write("/org/freedesktop/ScreenSaver: org.freedesktop.ScreenSaver.ActiveChanged (true,)\n")
        self.lock.flush()
        end = time.time() + 5
        while time.time() < end and not os.path.exists(self.dir + "/usage/usage.jsonl"):
            time.sleep(.05)
        self.assertEqual([r["app"] for r in self.rows()], ["Editor"])
        self.p.stdin.write(b"not json\n[]\n7\n")
        self.say(page="agenda", **{"from": "web"})
        self.p.stdin.close()
        self.assertEqual(self.p.wait(5), 0)
        self.assertEqual([list(r)[1] for r in self.rows()], ["app", "page"])
        self.assertEqual(self.p.stderr.read().count(b"line not used"), 3)

    def test_sigterm_writes_what_was_open(self):
        self.say(app="Editor")
        time.sleep(3)
        self.p.send_signal(signal.SIGTERM)
        self.assertEqual(self.p.wait(5), 0)
        self.assertEqual([r["app"] for r in self.rows()], ["Editor"])


if __name__ == "__main__":
    unittest.main()
