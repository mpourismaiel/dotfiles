import sys, datetime
sys.path.insert(0, "../pill-ui")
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

# a day runs from 06:00 to 06:00
import re
from usage_report import day, DAY_STARTS
D = datetime.datetime
assert day(D(2026, 12, 29, 5, 59).timestamp()) == datetime.date(2026, 12, 28)
assert day(D(2026, 12, 29, 6, 0).timestamp()) == datetime.date(2026, 12, 29)
assert day(D(2027, 1, 1, 0, 30).timestamp()) == datetime.date(2026, 12, 31)
assert int(re.search(r"DAY_STARTS,AWAY,MOST=(\d+)", open("hammerspoon/habits.lua").read())[1]) == DAY_STARTS, "both files must start the day at the same hour"
night = "\n".join(report([{"app": "Editor", "seconds": 3600, "at": at(23, 1)}, {"app": "Editor", "seconds": 3600, "at": at(3)}], 30, now))
assert "2026-12-27    2.0 h" in night and "2026-12-28 " not in night, night
print("PASS usage day: work past midnight counts for the day before")

# Habit hints. Six made-up finished days; stay(n, from, to) is an app n days ago, in hours.
now = D(2026, 12, 28, 20, 0).timestamp()
def stay(n, start, end, app="Editor"):
    base = D(2026, 12, 28) - datetime.timedelta(days=n)
    return {"app": app, "seconds": round((end - start) * 3600), "at": (base + datetime.timedelta(hours=end)).timestamp()}
def find(rows):
    return {i: (n, w) for i, n, w in hints(rows, now)}
def days(make, hit=6, total=6, other=None):
    """make(n) on the first hit days, plain or other days for the rest."""
    plain = other or (lambda n: [stay(n, 10 + n * 2, 11 + n * 2)])
    return [r for n in range(1, total + 1) for r in (make(n) if n <= hit else plain(n))]

scattered = days(lambda n: [], 0)
assert find(scattered) == {}, find(scattered)

# Each pattern just above and just below its limit: (id, over, under, name)
minute = 1 / 60
def checks(per_hour):
    def make(n):
        h, rows = 7 + 2 * n, []
        for i in range(per_hour):
            a = h + i / per_hour
            rows += [stay(n, a, a + .5 / per_hour, "Editor"), stay(n, a + .5 / per_hour, a + 1 / per_hour, "\u200eWhatsApp")]
        return rows
    return make
spread = lambda n: [stay(n, 7 + 2 * n, 8 + 2 * n)]
limits = [
    ("late", lambda n: spread(n) + [stay(n, 24, 24.5)], lambda n: spread(n) + [stay(n, 24, 24.5 - minute)], "Stop by midnight"),
    ("breaks", lambda n: [stay(n, 7 + 2 * n, 8 + 2 * n), stay(n, 8 + 2 * n + 4 * minute, 8.5 + 2 * n)],
     lambda n: [stay(n, 7 + 2 * n, 8 + 2 * n), stay(n, 8 + 2 * n + 5 * minute, 8.5 + 2 * n + 5 * minute)], "Take a break every 90 minutes"),
    ("chat", checks(6), checks(5), "Check chat at set times"),
    ("busy", lambda n: [stay(n, 14.5, 15.5), stay(n, 17 + n, 17.5 + n)], lambda n: [stay(n, 14.5, 15.5 - minute), stay(n, 17 + n, 17.5 + n)], "No meetings 14:00 to 16:00"),
    ("start", lambda n: [stay(n, 9 + n % 2 * 1.5, 10.5 + n % 2 * 1.5)], lambda n: [stay(n, 9 + n % 2 * (1.5 + minute), 10.5 + n % 2 * 1.5)], "Start by 10:00"),
    ("stop", lambda n: [stay(n, 10 + n, 11 + n), stay(n, 20 + n % 2 * 1.5, 20.5 + n % 2 * 1.5)],
     lambda n: [stay(n, 10 + n, 11 + n), stay(n, 20 + n % 2 * (1.5 + minute), 20.5 + n % 2 * (1.5 + minute))], "Stop by 21:30"),
    ("plan", lambda n: spread(n) + [{"page": "agenda", "seconds": 60, "at": at(11, n) + 3540}],
     lambda n: spread(n) + [{"page": "agenda", "seconds": 60, "at": at(12, n) + 60}], "Check Agenda in the morning"),
]
for name, over, under, title in limits:
    # Ordinary days that end far from the evening, so they cannot join the "stop" group.
    fill = (lambda n: [stay(n, 2 * n + 3, 2 * n + 4)]) if name == "stop" else None
    got = find(days(over))
    assert got.get(name, [""])[0] == title, (name, got)
    assert name not in find(days(under)), (name, "just below", find(days(under)))
    assert name in find(days(over, 4, 6, fill)), (name, "4 of 6 days is enough", find(days(over, 4, 6, fill)))
    assert name not in find(days(over, 3, 6, fill)), (name, "3 of 6 days is not", find(days(over, 3, 6, fill)))
    assert name not in find(days(over, 3, 3, fill)), (name, "three days of data is too little")
    assert name in find(days(over, 4, 4, fill)), (name, "four days of data is enough")
    assert all(len(n) <= 40 for n, _ in got.values()), "the Habits page takes 40 letters"

tasks = lambda good, bad: scattered + [{"task": "done", "kind": "task", "due": -(i >= good), "at": at(10, 2)} for i in range(good + bad)]
assert "finish" in find(tasks(7, 3)) and "finish" not in find(tasks(6, 4)) and "finish" not in find(tasks(4, 0)), "7 of 10, and five at least"

# A night that runs past midnight is the end of its day, never the start of the next.
nights = days(lambda n: [stay(n, 12.5, 14), stay(n, 23, 26)])
got = find(nights)
assert got["start"][0] == "Start by 12:30" and got["late"][1] == "You kept going past midnight on 6 of 6 days, typically for 2 h", got
assert "stop" not in got, "late already says it"
assert find(nights + [stay(n, 7.5, 7.7) for n in range(1, 7)])["start"][0] == "Start by 12:30", "a glance is not a start"
# Today is not over, a day under an hour is not a day, and nothing older than a week counts.
assert "late" not in find(days(lambda n: spread(n) + [stay(n, 24, 25)], 3) + [stay(0, 10, 11), stay(0, 11, 19)])
assert find([stay(n, 23.5, 24.5 - minute) for n in range(1, 7)]) == {}
assert find([stay(n, 23, 25) for n in range(8, 14)]) == {}
# What you use most is no habit.
assert not [i for i in find(nights) if i.startswith("app:")]
print("PASS habit hints: each just above and just below its limit, late nights, unfinished days")
