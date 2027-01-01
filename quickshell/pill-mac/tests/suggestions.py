# Suggestions found in made-up records: each rule just above and just below its limit.
import datetime, io, json, re, subprocess, sys, tempfile, os
sys.path.insert(0, "../pill-ui")
import suggestions
from suggestions import find, order
D = datetime.datetime
NOW = D(2026, 12, 28, 12).timestamp()
at = lambda d, h=10, m=0: (D(2026, 12, 28, h, m) - datetime.timedelta(days=d)).timestamp()
ui = open("../pill-ui/dock.js").read()
TILES = json.loads(re.search(r"const toolTiles=HOST\.tiles\|\|(\[\[.*?\]\]);", ui, re.S)[1])
LOOKS = {"orbit": "Orbit", "watch": "Night watch"}
BARS = {"capsules": {"name": "Capsules"}, "line": {"name": "One line"}}
STATE = {"tiles": TILES, "dock": True, "look": "orbit", "bar": "capsules", "looks": LOOKS, "bars": {k: v["name"] for k, v in BARS.items()}}


def uses(row, days, times):
    """The same use, `times` a day on each of these days ago."""
    return [dict(row, at=at(d, 10, i)) for d in days for i in range(times)]


page = lambda name, days, times: uses({"page": name, "seconds": 5}, days, times)
tool = lambda name, days, times: uses({"action": "tool", "detail": name}, days, times)
ids = lambda rows, **more: [s["id"] for s in find(rows, {**STATE, **more}, NOW)]
WEEK = range(1, 6)
base = page("home", WEEK, 1)  # five days of use, for the count of days

# Nothing to go on.
assert ids([]) == [] and find(base, {}, NOW) == [], "an empty state suggests nothing"
assert ids(tool("Updates", range(1, 4), 9)) == [], "three days are too few"
assert ids(tool("Updates", range(1, 5), 9)) == ["tools:Updates"], "four days are enough"
# Today is not over, and what is older than two weeks is forgotten.
assert ids(tool("Updates", range(0, 4), 9)) == [], "today counts"
assert ids(tool("Updates", range(12, 16), 9)) == [] and ids(tool("Updates", range(11, 15), 9)) == ["tools:Updates"], "older than 14 days"
# At least half of the days on which the Pill was used.
long = page("home", range(1, 11), 1)
assert ids(long + tool("Updates", range(1, 5), 5)) == [] and ids(long + tool("Updates", range(1, 6), 5)) == ["tools:Updates"], "half of the days"
# Enough uses, and one busy day counts for little.
assert ids(tool("Updates", range(1, 5), 1) + tool("Updates", [5], 3)) == [], "seven uses"
assert ids(tool("Updates", range(1, 5), 1) + tool("Updates", [5], 4)) == ["tools:Updates"], "eight uses"
assert ids(tool("Habits", WEEK, 3) + tool("Updates", WEEK, 1) + tool("Updates", [1], 50))[0] == "tools:Habits", "an hour of trying out is not use"

# The lead over what it passes: half as much again, and four more.
def lead(a, b):
    row = lambda name, n: [r for i in range(n) for r in tool(name, [1 + i % 5], 1)]
    return "tools:Updates" in ids(row("Updates", a) + row("Storage", b) + row("Activity", b) + row("Shelf", b))
assert lead(9, 5) and not lead(8, 5), "four more"
assert lead(12, 8) and not lead(11, 8) and not lead(12, 9) and not lead(20, 20), "the lead"
assert lead(30, 20) and not lead(29, 20), "half as much again"
two = tool("Updates", WEEK, 4) + tool("Storage", WEEK, 4)
assert all(s["before"] != "Storage" for s in find(two, STATE, NOW)), "a tie never swaps the two"
# One place is not worth a card.
last = TILES[-3:]
near = tool("Updates", WEEK, 6) + [r for t in TILES[:-3] for r in (page(t[2], WEEK, 6) if t[1] == "open" else uses({"action": {"toolOpen": "tool"}.get(t[1], t[1]), "detail": t[2]}, WEEK, 6))]
assert last[1][0] == "Updates" and ids(near, dock=False) == [], "one place"

# A page that was only passed on the way was not used.
assert ids(uses({"page": "appearance", "seconds": .4}, WEEK, 4)) == []
assert ids(page("appearance", WEEK, 4)) == ["tools:Appearance"]
s = find(page("appearance", WEEK, 4), STATE, NOW)[0]
assert s["title"] == "Appearance first in Tools" and "on 5 of 5 days" in s["why"] and s["before"] == TILES[0][0], s

# It settles. Accept everything for a month of the same use: each id comes once, then silence.
rows = page("appearance", WEEK, 6) + tool("Updates", WEEK, 4) + page("menu", WEEK, 5) + page("launcher", WEEK, 3) + base
made, seen = [], []
for _ in range(40):
    new = find(rows, {**STATE, "changes": made}, NOW)
    if not new: break
    assert new[0]["id"] not in seen, "came back: " + new[0]["id"]
    seen.append(new[0]["id"]); made.append(new[0])
assert not new and 3 <= len(seen) < 10, seen
# Use that turns around does not bring an accepted change back either.
turned = tool("Updates", WEEK, 9) + page("appearance", WEEK, 2)
assert all(i not in ids(turned, changes=made) for i in seen), "flip"
# Refused and undone are both in `gone`.
assert "tools:Appearance" in ids(rows) and "tools:Appearance" not in ids(rows, gone=["tools:Appearance"])

# A tool that is hidden or gone is not suggested, and not counted as passed. A new one can be.
assert ids(page("appearance", WEEK, 4), hide=["appearance"]) == []
assert ids(page("appearance", WEEK, 4), tiles=TILES[:-1]) == []
assert ids(tool("Brand", WEEK, 4), tiles=TILES + [["Brand", "toolOpen", "Brand"]]) == ["tools:Brand"]
stale = [{"id": "tools:Gone", "kind": "tools", "name": "Gone", "before": "Habits"}, "junk"]
assert ids(page("appearance", WEEK, 4), changes=stale) == ["tools:Appearance"], "a saved step of a removed tool"
assert order(["a", "b", "c"], [{"name": "x", "before": "a"}, {"name": "c", "before": "x"}]) == ["c", "a", "b"]

# Keys on the bar: one place is enough, and only on their own side.
assert ids(page("launcher", WEEK, 3) + page("windows", WEEK, 2)) == ["dock:launcher", "dock:windows"]
assert ids(page("launcher", WEEK, 3) + page("clock", WEEK, 3), dock=False) == []
near = find(page("menu", WEEK, 4) + page("tray", WEEK, 4) + page("inbox", WEEK, 4), STATE, NOW)
assert not near, "tray, tools and inbox used as much"
assert not any(i in ("dock:inbox", "dock:later") for i in ids(page("inbox", WEEK, 9))), "the record can't tell Inbox and Later apart"
assert [x["before"] for x in find(page("launcher", WEEK, 6) + page("windows", WEEK, 6) + page("clock", WEEK, 1), STATE, NOW) if x["id"] == "dock:windows"] == ["clock"]

# The view visits end in.
view = lambda v, days, n=1: uses({"action": "viewed", "detail": v}, days, n)
assert ids(base + view("calendar:persian", WEEK) + view("calendar:persian", [1])) == ["view:calendar:persian"], "six visits"
assert ids(base + view("calendar:persian", WEEK)) == [], "five visits"
assert ids(base + view("calendar:persian", range(1, 5), 2) + view("calendar:gregorian", [5], 2)) == ["view:calendar:persian"], "8 of 10"
assert ids(base + view("calendar:persian", range(1, 5), 2) + view("calendar:gregorian", [5], 3)) == [], "8 of 11"
assert ids(base + view("calendar:persian", range(1, 4), 4)) == [], "three days"
assert ids(base + view("calendar:gregorian", WEEK, 3) + view("done:Quarter", WEEK, 3) + view("inbox:All", WEEK, 3)) == [], "what it opens with anyway"
assert ids(base + view("done:Week", WEEK, 2) + view("inbox:Home", WEEK, 2)) == ["view:done:Week", "view:inbox:Home"]
assert ids(base + view("finance:Plans", WEEK, 3) + view("calendar", WEEK, 3)) == [], "other pages"
taken = [{"id": "view:calendar:persian", "kind": "view", "page": "calendar", "value": "persian"}]
assert ids(base + view("calendar:gregorian", WEEK, 2), changes=taken) == ["view:calendar:gregorian"], "the other way after a real change of use"
assert ids(base + view("calendar:persian", WEEK, 2), changes=taken, gone=["view:calendar:gregorian"]) == []

# A theme or bar for a part of the day: picked, and kept for half an hour.
def evenings(days, action="look", value="watch", other="orbit", hour=20):
    """Picked at this hour, and the other one again at 08:00 the next morning."""
    return sorted(({"action": action, "detail": v, "at": t} for d in days for v, t in ((value, at(d, hour)), (other, at(d - 1, 8)))), key=lambda r: r["at"])
def short(minutes):
    """Picked at 05:35, still the evening before, and changed back this much later."""
    return sorted(({"action": "look", "detail": v, "at": at(d - 1, 5, 35) + t} for d in WEEK for v, t in (("watch", 0), ("orbit", 60 * minutes))), key=lambda r: r["at"])
assert "look:evening:watch" in ids(base + evenings(WEEK)) and "look:evening:watch" in ids(base + evenings(range(1, 5)))
assert ids(base + evenings(range(1, 4))) == [], "three evenings"
assert "look:evening:watch" in ids(base + short(30)) and ids(base + short(29)) == [], "changed back within half an hour"
assert "bar:evening:line" in ids(base + evenings(WEEK, action="layout", value="line", other="capsules"))
assert "look:evening:watch" not in ids(base + evenings(WEEK), look="watch"), "it is the theme already"
assert ids(base + evenings(WEEK, value="gone")) == [], "a theme that no longer exists"
assert "look:evening:watch" in ids(base + evenings(WEEK, hour=18)) and "look:afternoon:watch" in ids(base + evenings(WEEK, hour=17)), "18:00"
taken = [{"id": "look:evening:watch", "kind": "look", "part": "evening", "value": "watch"}]
assert "look:evening:watch" not in ids(base + evenings(WEEK), changes=taken)
mixed = [r for d in WEEK for r in evenings([d], value="watch" if d % 2 else "orbit", other="orbit" if d % 2 else "watch")]
assert "look:evening:watch" not in ids(base + sorted(mixed, key=lambda r: r["at"])), "no clear favourite"

# No page, app or view name from the record gets into a title except a view of a known page.
odd = [{"app": "Secret", "seconds": 99, "at": at(d)} for d in WEEK] + uses({"action": "launchPath"}, WEEK, 9) + uses({"action": "quick", "detail": "wifi"}, WEEK, 9)
assert ids(odd + base) == []

# As the host runs it: the state on stdin, a list on stdout.
with tempfile.TemporaryDirectory() as folder:
    now = datetime.datetime.now()
    with open(folder + "/usage.jsonl", "w") as f:
        for d in range(1, 6):
            for i in range(4):
                f.write(json.dumps({"page": "appearance", "seconds": 5, "at": (now.replace(hour=10, minute=i) - datetime.timedelta(days=d)).timestamp()}) + "\n")
    out = subprocess.run([sys.executable, "-I", "-B", "../pill-ui/suggestions.py", "--folder", folder], input=json.dumps(STATE), capture_output=True, text=True, check=True).stdout
    assert [s["id"] for s in json.loads(out)] == ["tools:Appearance"], out
    assert os.listdir(folder) == ["usage.jsonl"], "it only reads"

# A Mac gives no folder: the record is in its usual place under the home.
with tempfile.TemporaryDirectory() as home:
    usual = home + "/Library/Application Support/Pill"
    os.makedirs(usual)
    with open(usual + "/usage.jsonl", "w") as f:
        for d in range(1, 6):
            for i in range(4):
                f.write(json.dumps({"page": "appearance", "seconds": 5, "at": (now.replace(hour=10, minute=i) - datetime.timedelta(days=d)).timestamp()}) + "\n")
    env = {**os.environ, "HOME": home, "XDG_STATE_HOME": home + "/state"}
    out = subprocess.run([sys.executable, "-I", "-B", "../pill-ui/suggestions.py"], input=json.dumps(STATE), capture_output=True, text=True, check=True, env=env).stdout
    assert [s["id"] for s in json.loads(out)] == (["tools:Appearance"] if sys.platform == "darwin" else []), out

# What the page and the finder both know must be the same.
js = open("../pill-ui/suggest.js").read()
assert json.loads(re.search(r"const dockSides=(\[\[.*?\]\]);", js)[1]) == suggestions.DOCK
assert dict(re.findall(r'(\w+):"(\d\d:\d\d)"', re.search(r"const partStarts=\{(.*?)\}", js)[1])) == {n: "%02d:00" % a for n, a, _ in suggestions.PARTS}
pill = open("../pill-ui/pill.js").read()
assert re.search(r'inboxScope\s*=\s*"All"', pill) and 'period = "%s"' % suggestions.FIRST["done"] in pill and "let jal = false" in pill
assert set(re.findall(r"^  (\w+):\{now", js, re.M)) == set(suggestions.FIRST) == set(suggestions.PAGES)
print("PASS suggestions: limits, ties, busy days, no way back, refused, hidden and new tools")
