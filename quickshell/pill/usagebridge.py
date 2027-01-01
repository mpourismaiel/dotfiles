#!/usr/bin/env python3
"""The usage record and the habits found in it, on this computer only.

UsageState.qml runs this while Settings → Habit Tracker → "Find habits" is on, and not
otherwise. It gets names and states, never a window title, text, link or amount, and it
checks every line again before it writes one. No network, and nothing but Python needed.

The record is <folder>/usage.jsonl, one JSON line for each thing, with "at", the second it
ended. The rows are those of the Mac (pill-mac/hammerspoon/usage.lua), so both use the same
finder, ../pill-ui/usage_report.py:
  {app, seconds}        an app in front while the computer was in use
  {page, seconds}       time on a Pill page
  {action, detail?}     a control used
  {task, kind, due}     a task on the web pages: add, done, undone or remove. due is the
                        days from today to its day
The Mac also writes the workspace of an app and every habit tick. Here habiq keeps the habits.

Found habits wait in <folder>/hints.json until someone is at the computer. Then one card
comes and stays until it is opened or closed. It counts as shown once it was drawn.

usage: usagebridge.py <folder>, one JSON object per line
stdin   {"app": name or ""} {"idle": bool}   nothing touched for AWAY seconds
        {"away": bool}                       the same for a minute, for the card only
        {"mic": bool} {"page": name or "", "from": bar} {"action": name, "detail": word}
        {"task": verb, "kind": k, "due": days}
        {"names": [habits that exist]} {"blocked": bool}   private, quiet, a meeting, …
        {"shown": true} {"answered": true} {"dismiss": id}
stdout  {"hints": [{id, name, why}]} {"card": {title, text}} {"drop": true}
        {"here": bool}   someone is there and no habit card is up, so a suggestion may ask
exit    0 when stdin closes or on SIGTERM. What was open is written first.
"""
import datetime
import json
import os
import re
import select
import signal
import subprocess
import sys
import time

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(os.path.dirname(os.path.realpath(__file__)), "../pill-ui"))
import usage_report  # noqa: E402

AWAY = 300          # seconds without keys or pointer that end a stay; UsageState.qml has it too
PIECE = 300         # a long stay is written in pieces of about this length
SHORTEST = 2
STEP = 15           # seconds between two looks
FULL = 5_000_000    # bytes, then the file is set aside under its date
MOST = 3            # habits on one card
WORD = re.compile(r"[A-Za-z][\w .:-]{0,39}")
TASKS, KINDS = ("add", "done", "undone", "remove"), ("task", "meeting", "finance")


def word(value, limit=20):
    return value if isinstance(value, str) and len(value) <= limit and WORD.fullmatch(value) else None


class Record:
    def __init__(self, folder, clock=time.time):
        self.path, self.clock = os.path.join(folder, "usage.jsonl"), clock
        os.makedirs(folder, mode=0o700, exist_ok=True)
        self.app, self.since, self.pages = "", None, {}
        self.idle = self.mic = self.locked = False
        self.last = self.now()

    def now(self):
        return int(self.clock())

    def write(self, **row):
        try:
            if os.path.getsize(self.path) > FULL:  # Set aside, never overwritten.
                os.rename(self.path, self.path + time.strftime(".%Y%m%d-%H%M%S", time.localtime(self.clock())))
        except OSError:
            pass
        with open(os.open(self.path, os.O_WRONLY | os.O_APPEND | os.O_CREAT, 0o600), "a", encoding="utf-8") as f:
            f.write(json.dumps({"at": self.now(), **row}, ensure_ascii=False) + "\n")

    # ---- apps ----
    def in_use(self):
        # A call counts as use while the microphone is on.
        return not self.locked and (not self.idle or self.mic)

    def end(self, at):
        if self.since is not None and at - self.since >= SHORTEST:
            self.write(app=self.app, seconds=at - self.since, at=at)
        self.since = None

    def begin(self, now):
        if self.since is None and self.app and self.in_use():
            self.since = now

    def look(self):
        """The time now. After a sleep, the stay ended where it was last seen."""
        now, before = self.now(), self.last
        self.last = now
        if now - before > STEP * 4:
            self.end(before)
        elif self.since is not None and now < self.since:  # the clock was set back
            self.since = None
        return now

    def front(self, name):
        name = name[:60] if isinstance(name, str) else ""
        now = self.look()
        if name != self.app:
            self.end(now)
            self.app = name
        self.begin(now)

    def set(self, **state):
        """idle, mic or locked changed."""
        now, was, calling = self.look(), self.in_use(), self.mic
        for key, value in state.items():
            setattr(self, key, value is True)
        if was and not self.in_use() and self.since is not None:
            # The report of idleness comes AWAY seconds after the last key.
            late = self.idle and not self.locked and not calling
            self.end(max(self.since, now - AWAY) if late else now)
        self.begin(now)

    def tick(self):
        now = self.look()
        self.begin(now)
        # Someone may have left without being idle for long enough to tell. Only what is
        # older than that is certain, so only that is written.
        sure = now if self.idle and self.mic else now - AWAY
        if self.since is not None and sure - self.since >= PIECE:
            self.end(sure)
            self.since = sure

    # ---- the Pill ----
    def page(self, name, bar=""):
        """A page is up on one bar. "" or "idle" means none is."""
        name, now = word(name) or "idle", self.now()
        before = self.pages.get(bar)
        if before and before[0] == name:
            return
        if before and before[0] != "idle":
            self.write(page=before[0], seconds=now - before[1])
        self.pages[bar] = (name, now)

    def action(self, name, detail=None):
        if word(name):
            detail = word(detail, 40 if name == "viewed" else 20)
            self.write(action=name, **({"detail": detail} if detail else {}))

    def task(self, verb, kind, due):
        if verb in TASKS and kind in KINDS:
            whole = isinstance(due, int) and not isinstance(due, bool)
            self.write(task=verb, kind=kind, **({"due": due} if whole else {}))

    def close(self):
        self.end(self.look())
        for bar in list(self.pages):
            self.page("idle", bar)


class Habits:
    """What habits.lua does on a Mac: one search a day, and one card that waits."""

    def __init__(self, folder, record, say, find=None, clock=time.time):
        self.path, self.record, self.say, self.clock = os.path.join(folder, "hints.json"), record, say, clock
        self.search = find or (lambda: usage_report.hints(usage_report.read(folder), self.clock()))
        # found: the last search. said: ids on a card that was answered. card: the last
        # one that was on the screen. gone: ids that were tracked or dismissed.
        self.kept = {"found": {}, "said": [], "card": {}, "gone": []}
        try:
            with open(self.path, encoding="utf-8") as f:
                saved = json.load(f)
            self.kept.update({k: saved[k] for k, v in self.kept.items() if isinstance(saved.get(k), type(v))})
        except (OSError, ValueError, AttributeError):
            pass
        self.names = None           # the habits that exist; None until they are known
        self.blocked = self.away = True
        self.up = self.taken = False  # on the screen; taken down by private mode or quiet
        self.offered = self.told = None  # sent, but not drawn yet; the list that was sent

    def save(self):
        with open(os.open(self.path + ".new", os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), "w", encoding="utf-8") as f:
            json.dump(self.kept, f, ensure_ascii=False)
        os.replace(self.path + ".new", self.path)

    def add(self, key, ids):
        self.kept[key] += [i for i in ids if i not in self.kept[key]]

    def day(self):
        return str(usage_report.day(self.clock()))

    def list(self):
        exist = {str(n).lower() for n in self.names or []}
        return [h for h in self.kept["found"].get("list", []) if h["id"] not in self.kept["gone"] and h["name"].lower() not in exist]

    def tell(self):
        rows = self.list()
        if rows != self.told:
            self.told = rows
            self.say({"hints": rows})

    def find(self):
        now = datetime.datetime.fromtimestamp(self.clock())
        today, found = str(now.date()), self.kept["found"]
        if now.hour < 9 or found.get("day") == today:
            return
        rows = found.get("list", [])
        try:
            rows = [{"id": i, "name": n, "why": w} for i, n, w in self.search()]
        except Exception as error:  # An odd line in the record must not stop the record.
            print(f"usagebridge: no search today: {type(error).__name__}", file=sys.stderr)
        self.kept["found"] = {"day": today, "list": rows}
        self.save()

    def offer(self):
        if self.blocked:
            if self.up or self.offered:  # It comes back after them.
                self.up, self.taken, self.offered = False, self.up or self.taken, None
                self.say({"drop": True})
            return
        if self.away or self.record.locked or self.record.idle or self.record.mic or self.names is None:
            return
        if self.offered or self.up or not self.taken and self.kept["card"].get("day") == self.day():
            return
        fresh = [h for h in self.list() if h["id"] not in self.kept["said"]][:MOST]
        if not fresh:
            return
        self.offered = [h["id"] for h in fresh]
        one = len(fresh) == 1
        self.say({"card": {"title": fresh[0]["name"] if one else f"{len(fresh)} habits to look at",
                           "text": fresh[0]["why"] if one else " · ".join(h["name"] for h in fresh)}})

    def shown(self):
        if self.offered:
            self.kept["card"] = {"day": self.day(), "ids": self.offered}
            self.up, self.taken, self.offered = True, False, None
            self.save()

    def answered(self):
        """It was opened or closed, or the list that it leads to was used. One that was
        never drawn is not answered: it comes again."""
        ids = self.kept["card"].get("ids") or []
        if self.up or self.offered:
            self.say({"drop": True})
        self.up, self.taken, self.offered = False, False, None
        if ids:
            self.add("said", ids)
            self.kept["card"] = {"day": self.day(), "ids": []}
            self.save()

    def dismiss(self, name):
        if any(h["id"] == name for h in self.kept["found"].get("list", [])):
            self.add("gone", [name])
            self.save()
            self.answered()

    def tick(self):
        self.find()
        self.tell()
        self.offer()


class Bridge:
    def __init__(self, folder, say, clock=time.time, find=None):
        self.record = Record(folder, clock)
        self.habits = Habits(folder, self.record, say, find, clock)
        self.say, self.here = say, False

    def hear(self, said):
        r, h = self.record, self.habits
        if "app" in said:
            r.front(said["app"])
        for key in ("idle", "mic"):
            if key in said:
                r.set(**{key: said[key]})
        if "page" in said:
            r.page(said["page"], str(said.get("from", "")))
        if "action" in said:
            r.action(said["action"], said.get("detail"))
        if "task" in said:
            r.task(said["task"], said.get("kind"), said.get("due"))
        if isinstance(said.get("names"), list):
            h.names = said["names"]
            h.tell()
        if "away" in said:
            h.away = said["away"] is not False
        if "blocked" in said:
            h.blocked = said["blocked"] is not False
            if h.blocked:
                h.offer()  # takes the card down at once
        if said.get("shown"):
            h.shown()
        if said.get("answered"):
            h.answered()
        if "dismiss" in said:
            h.dismiss(said["dismiss"])
            h.tell()
        self.look()

    def look(self):
        r, h = self.record, self.habits
        here = not (h.away or r.locked or r.idle or r.mic or h.up or h.offered)
        if here != self.here:
            self.here = here
            self.say({"here": here})

    def tick(self):
        self.record.tick()
        self.habits.tick()
        self.look()


class Lock:
    """Whether the screen is locked, as KDE says it on D-Bus."""
    NAME = "org.freedesktop.ScreenSaver"

    def __init__(self):
        self.rest, self.process = b"", None
        try:
            self.process = subprocess.Popen(["gdbus", "monitor", "--session", "--dest", self.NAME], stdin=subprocess.DEVNULL, stdout=subprocess.PIPE)
            asked = subprocess.run(["gdbus", "call", "--session", "--dest", self.NAME, "--object-path", "/org/freedesktop/ScreenSaver",
                                    "--method", self.NAME + ".GetActive"], stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=5)
            self.on = "true" in asked.stdout
        except (OSError, subprocess.TimeoutExpired) as error:
            self.on = False
            print(f"usagebridge: the lock is not known, only idle time is: {type(error).__name__}", file=sys.stderr)

    def read(self):
        """The newest state after the monitor said something, or None."""
        block = os.read(self.process.stdout.fileno(), 65536)
        if not block:
            self.stop()
            return False  # It ended. Idle time still ends a stay.
        *lines, self.rest = (self.rest + block).split(b"\n")
        said = [b"true" in line for line in lines if b".ActiveChanged " in line]
        return said[-1] if said else None

    def stop(self):
        if self.process:
            self.process.terminate()
            self.process = None


def main(folder):
    def say(line):
        print(json.dumps(line), flush=True)

    def leave(*_):
        raise SystemExit(0)
    signal.signal(signal.SIGTERM, leave)
    bridge, lock, rest = Bridge(folder, say), None, b""
    try:
        lock = Lock()
        bridge.record.set(locked=lock.on)
        following = time.monotonic() + 3  # the first look comes after the first lines
        while True:
            wait = max(0, following - time.monotonic())
            ready = select.select([0] + ([lock.process.stdout] if lock.process else []), [], [], wait)[0]
            if lock.process and lock.process.stdout in ready:
                state = lock.read()
                if state is not None:
                    bridge.record.set(locked=state)
            if 0 in ready:
                block = os.read(0, 65536)
                if not block:
                    return
                *lines, rest = (rest + block).split(b"\n")
                for line in lines:
                    try:
                        bridge.hear(json.loads(line))
                    except (ValueError, TypeError, AttributeError) as error:
                        print(f"usagebridge: line not used: {type(error).__name__}", file=sys.stderr)
            if time.monotonic() >= following:
                bridge.tick()
                following = time.monotonic() + STEP
    except BrokenPipeError:
        os.dup2(os.open(os.devnull, os.O_WRONLY), 1)
    finally:
        bridge.record.close()
        if lock:
            lock.stop()


if __name__ == "__main__":
    if len(sys.argv) != 2 or not os.path.isabs(sys.argv[1]):
        sys.exit("usage: usagebridge.py <folder>")
    main(sys.argv[1])
