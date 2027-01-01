"""Changes to the Pill that fit how this person uses it, found in the usage record.

suggest.lua runs this on a Mac, pill/webhost.py on Linux. It only suggests. The page draws a picture, a card asks, and the host applies what was accepted.

find(rows, state) gives [{id, kind, title, why, …}], the most certain first. state is what
the host has now:
  tiles    the tiles of Tools: [[name, action, value], …]      hide   names not shown there
  dock     whether the open bar has keys on both sides of the middle
  look, bar, looks, bars   the theme and bar picked now, and the name of every one
  changes  what was accepted      gone   ids that were refused or undone

Every rule needs enough days and a clear lead, so nothing flips back and forth:
  - it looks at the last DAYS finished days, which start at 06:00 as in usage_report.py
  - on one day a thing counts at most BUSY times, so trying things out for an hour is not use
  - a tie, or a small lead, suggests nothing
  - an id is suggested once: accepted, refused or undone, it never comes back
usage: python3 suggestions.py [--folder <folder with usage.jsonl>] < state.json
"""
import collections
import datetime
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.realpath(__file__)))
import usage_report  # noqa: E402

DAYS = 14
LEAST = 4            # days, and at least half of the days on which the Pill was used
BUSY = 10            # uses of one thing that count on one day
USES = 8             # uses in all before something is worth moving
LEAD, MORE = 1.5, 4  # times as often, and that many uses more, than what it passes
FAR = 2              # places a tile must move, or the change is not worth it
VISITS, SHARE = 6, .8  # visits to a page, and the part of them that ended in one view
KEPT = 30 * 60       # a theme or bar counts when it stayed this long
PARTS = [("morning", 6, 12), ("afternoon", 12, 18), ("evening", 18, 30)]
CLOCK = {"morning": ("after 06:00", "12:00"), "afternoon": ("after 12:00", "18:00"), "evening": ("after 18:00", "06:00")}
# The keys on each side of the open bar from the middle outwards, as dockSides in suggest.js.
# Later opens the Inbox page too, so the record can't tell them apart: they go together.
DOCK = [["clock", "windows", "launcher"], ["inbox", "later", "tray", "menu"]]
KEYS = {"clock": "the clock", "windows": "Windows", "launcher": "Apps", "tray": "Tray", "menu": "Tools"}
# What each page opens with. In suggest.js pageViews has the same.
FIRST = {"calendar": "gregorian", "done": "Quarter", "inbox": "All"}
PAGES = {"calendar": "Calendar", "done": "Done", "inbox": "Inbox"}


def order(names, steps):
    """The order after these steps. suggestOrder in suggest.js does the same."""
    out = list(names)
    for s in steps:
        if s["name"] in out:
            out.remove(s["name"])
            out.insert(out.index(s["before"]) if s.get("before") in out else 0, s["name"])
    return out


def part(at):
    """The part of the day: evening goes on until 06:00."""
    hour = datetime.datetime.fromtimestamp(at).hour
    hour += 24 * (hour < usage_report.DAY_STARTS)
    return next(name for name, start, end in PARTS if start <= hour < end)


def opened(row):
    """What a row says was opened, as the action and value of a tile. None for other rows."""
    if "page" in row:
        # A page that was only passed on the way was not used.
        return ("open", row["page"]) if row.get("seconds", 0) >= 1 else None
    if row.get("action") == "tool":
        return ("toolOpen", row.get("detail"))
    if row.get("action") == "native":
        return ("native", row.get("detail"))
    return ("capture", "") if row.get("action") == "capture" else None


class Uses:
    """How often each thing was used, and on how many days."""

    def __init__(self, rows, day):
        per = collections.Counter((opened(r), day(r)) for r in rows if opened(r))
        self.times, self.days = collections.Counter(), collections.Counter()
        for (thing, _), n in per.items():
            self.times[thing] += min(n, BUSY)
            self.days[thing] += 1

    def leads(self, one, other):
        a, b = self.times[one], self.times[other]
        return a >= b * LEAD and a >= b + MORE


def moved(names, thing, uses, need, far):
    """Names that should come earlier, the most used first: (name, the one it goes before,
    whether it leads all others). thing(name) is what the record calls it."""
    for name in sorted(names, key=lambda n: -uses.times[thing(n)]):
        t = thing(name)
        if uses.times[t] < USES or uses.days[t] < need:
            continue
        now = names.index(name)
        to = now
        while to and uses.leads(t, thing(names[to - 1])):  # It stops behind one that is used as much.
            to -= 1
        if now - to >= far:
            yield name, names[to], to == 0 and all(uses.leads(t, thing(o)) for o in names if o != name)


def find(rows, state, now=None):
    now = now or datetime.datetime.now().timestamp()
    today = usage_report.day(now)
    first = today - datetime.timedelta(days=DAYS)
    day = lambda r: usage_report.day(r["at"])  # noqa: E731
    rows = sorted((r for r in rows if ("page" in r or "action" in r) and first <= day(r) < today), key=lambda r: r["at"])
    used = len({day(r) for r in rows})
    if used < LEAST:
        return []
    need = max(LEAST, -(-used // 2))
    on = lambda n: "on %d of %d days" % (n, used)  # noqa: E731
    changes = [c for c in state.get("changes") or [] if isinstance(c, dict)]
    made = lambda kind: [c for c in changes if c.get("kind") == kind]  # noqa: E731
    over = set(state.get("gone") or []) | {c.get("id") for c in changes}
    found = []

    def add(kind, rest, title, why, **more):
        if kind + ":" + rest not in over:
            found.append({"id": kind + ":" + rest, "kind": kind, "title": title, "why": why, **more})

    # The view that visits to a page end in.
    ends = collections.defaultdict(list)
    for r in rows:
        page, _, view = str(r.get("detail") or "").partition(":") if r.get("action") == "viewed" else ("", "", "")
        if view and page in FIRST:
            ends[page].append((view, day(r)))
    for page, visits in ends.items():
        view, times = collections.Counter(v for v, _ in visits).most_common(1)[0]
        days = len({d for v, d in visits if v == view})
        set_now = next((c["value"] for c in reversed(made("view")) if c.get("page") == page), FIRST[page])
        if view != set_now and len(visits) >= VISITS and times >= SHARE * len(visits) and days >= need:
            how = "in the %s view" % view.capitalize() if page == "calendar" else "on " + view
            add("view", page + ":" + view, "%s opens %s" % (PAGES[page], how),
                "You leave %s in this view almost every time, %s." % (PAGES[page], on(days)), page=page, value=view)

    # A theme or bar that is picked again and again in the same part of the day.
    for kind, action, names in (("look", "look", state.get("looks") or {}), ("bar", "layout", state.get("bars") or {})):
        picks = [r for r in rows if r.get("action") == action and r.get("detail") in names]
        kept = {}
        for i, r in enumerate(picks):
            until = picks[i + 1]["at"] if i + 1 < len(picks) else now
            fresh = i == 0 or picks[i - 1]["detail"] != r["detail"]  # the same one again is no change
            if until - r["at"] >= KEPT and fresh:
                kept[(day(r), part(r["at"]))] = r["detail"]
        for when, _, _ in PARTS:
            there = [v for (_, p), v in kept.items() if p == when]
            if not there:
                continue
            value, days = collections.Counter(there).most_common(1)[0]
            already = next((c["value"] for c in reversed(made(kind)) if c.get("part") == when), None)
            if days >= need and days >= SHARE * len(there) and value not in (already, state.get(kind)):
                start, end = CLOCK[when]
                add(kind, when + ":" + value, "%s%s in the %s" % (names[value], " bar" if kind == "bar" else "", when),
                    "You picked it %s %s. It could come by itself, and go again at %s." % (start, on(days), end), part=when, value=value)

    uses = Uses(rows, day)
    hide = {str(n).lower() for n in state.get("hide") or []}
    tiles = {t[0]: (t[1], t[2]) for t in state.get("tiles") or [] if t[0].lower() not in hide}
    names = order(tiles, made("tools"))
    for name, before, most in moved(names, tiles.get, uses, need, FAR):
        days = on(uses.days[tiles[name]])
        add("tools", name, name + (" first" if names[0] == before else " before " + before) + " in Tools",
            "You open %s most, so it could come first. You used it %s." % (name, days) if most else
            "You open %s more than what comes before it, %s." % (name, days), name=name, before=before)

    for side in DOCK if state.get("dock") else []:
        keys = order(side, [c for c in made("dock") if c.get("name") in side])
        for name, before, _ in moved(keys, lambda k: ("open", "inbox" if k == "later" else k), uses, need, 1):
            if name in KEYS:
                add("dock", name, KEYS[name][0].upper() + KEYS[name][1:] + " closer to the middle",
                    "You open %s more than what is beside it on the bar, %s." % (KEYS[name], on(uses.days[("open", name)])), name=name, before=before)
    return found


if __name__ == "__main__":
    args = sys.argv[1:]
    json.dump(find(usage_report.read(*args[1:2] if args[:1] == ["--folder"] else ()), json.load(sys.stdin)), sys.stdout)
