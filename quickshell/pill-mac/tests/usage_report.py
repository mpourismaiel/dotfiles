import sys, datetime
sys.path.insert(0, "hammerspoon")
from usage_report import report, hints
now = datetime.datetime(2026, 12, 28, 12, 0).timestamp()
at = lambda h, d=0: datetime.datetime(2026, 12, 28 - d, h, 0).timestamp()
rows = [
    {"app": "Browser", "seconds": 3600, "space": "Work", "at": at(10)},
    {"app": "Editor", "seconds": 1800, "space": "Home", "at": at(11)},
    {"app": "Browser", "seconds": 1800, "at": at(9, 1)},
    {"habit": "Read", "day": "2026-12-27", "state": 1, "at": at(8, 1)},
    {"habit": "Read", "day": "2026-12-28", "state": 2, "at": at(8)},
    {"habit": "Read", "day": "2026-12-28", "state": 1, "at": at(9)},
    {"task": "add", "kind": "task", "due": 0, "at": at(9)},
    {"task": "done", "kind": "task", "due": -2, "at": at(10)},
    {"task": "done", "kind": "task", "due": 0, "at": at(11)},
    {"page": "agenda", "seconds": 600, "at": at(10)},
    {"action": "quick", "detail": "volume", "at": at(10)},
    {"app": "Old", "seconds": 99999, "at": now - 40 * 86400},
]
text = "\n".join(report(rows, 30, now))
assert "Browser" in text and "1.5 h" in text and "Old" not in text, text
assert "Work" in text and "Home" in text and "no workspace" in text, text
assert "Read" in text and "done 2, missed 0" in text and "streak 2" in text, text
assert "late: 1 (median 2 days)" in text and "agenda" in text and "quick volume" in text, text
assert report([], 30, now) == ["No rows in the last 30 days."]
print("PASS usage report: apps, workspaces, hours, habits, tasks, pages")

# habit hints
import datetime as _d
now = _d.datetime(2026, 12, 28, 20, 0).timestamp()
week = []
for n in range(1, 7):
    day = _d.datetime(2026, 12, 28 - n, 9, 5).timestamp()
    week.append({"at": day + 1800, "app": "Read", "seconds": 1800, "space": "Work"})
    week.append({"at": day + 600, "page": "agenda", "seconds": 60})
    week.append({"at": day + 3000, "task": "done", "kind": "task", "due": 0})
got = {i: n for i, n, w in hints(week, now)}
assert got.get("start") == "Start before 09:30", got
assert "plan" in got and "finish" in got and got.get("app:Read") == "Read every day", got
assert hints(week[:6], now) == [], "too little data must give no hints"
print("PASS habit hints")
