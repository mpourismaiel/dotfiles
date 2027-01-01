"""What the usage record says, in numbers, and the habits it suggests.

Both Pills use this one file. On a Mac habits.lua runs it with --hints; on Linux
pill/usagebridge.py imports it. The rows are described in pill-mac/hammerspoon/usage.lua.

Reads usage.jsonl and the dated files beside it, and prints totals for apps, workspaces,
hours of the day, habits, tasks and Pill pages. It only reads, and prints no titles.
usage: python3 usage_report.py [days] [--folder <folder with usage.jsonl>]
"""
import collections, datetime, glob, json, os, statistics, sys

# A day runs from 06:00 to 06:00, so work past midnight belongs to the day before.
# habits.lua on the Mac has the same hour, and tests/usage_report.py checks that they match.
DAY_STARTS = 6


def own_folder():
    """Where this computer's Pill keeps the record. Quickshell has one state folder for each
    start path, so on Linux it is the one written last."""
    if sys.platform == "darwin":
        return os.path.expanduser("~/Library/Application Support/Pill")
    state = os.environ.get("XDG_STATE_HOME") or os.path.expanduser("~/.local/state")
    found = glob.glob(os.path.join(glob.escape(state), "quickshell", "by-shell", "*", "usage", "usage.jsonl"))
    return os.path.dirname(max(found, key=os.path.getmtime)) if found else os.path.join(state, "quickshell")


def read(folder=None):
    rows = []
    for path in sorted(glob.glob(os.path.join(glob.escape(folder or own_folder()), "usage.jsonl*"))):
        with open(path, encoding="utf-8") as f:
            for line in f:
                try:
                    row = json.loads(line)
                except ValueError:
                    continue
                if isinstance(row, dict) and isinstance(row.get("at"), (int, float)):
                    rows.append(row)
    return rows


def day(at):
    """The date of the usage day a moment belongs to."""
    t = datetime.datetime.fromtimestamp(at)
    return t.date() - datetime.timedelta(days=t.hour < DAY_STARTS)


def hours(seconds):
    return "%.1f h" % (seconds / 3600)


def table(counter, total, limit=10, show=hours):
    return ["  %-24s %8s  %3d%%" % (name[:24], show(n), round(100 * n / total) if total else 0)
            for name, n in counter.most_common(limit)]


def report(rows, days=30, now=None):
    now = now or datetime.datetime.now().timestamp()
    rows = [r for r in rows if r["at"] >= now - days * 86400]
    if not rows:
        return ["No rows in the last %d days." % days]
    out = ["Last %d days: %d rows, from %s" % (days, len(rows), day(min(r["at"] for r in rows)))]

    apps = [r for r in rows if "app" in r]
    if apps:
        total = sum(r["seconds"] for r in apps)
        by_app, by_space = collections.Counter(), collections.Counter()
        by_day, by_hour = collections.Counter(), collections.Counter()
        for r in apps:
            by_app[r["app"]] += r["seconds"]
            by_space[r.get("space", "no workspace")] += r["seconds"]
            start, end = r["at"] - r["seconds"], r["at"]
            by_day[day(start)] += r["seconds"]
            at = start
            while at < end:  # a stay can cross an hour
                edge = min(end, (int(at) // 3600 + 1) * 3600)
                by_hour[datetime.datetime.fromtimestamp(at).hour] += edge - at
                at = edge
        out += ["", "Apps, while the computer was in use: %s" % hours(total)] + table(by_app, total)
        out += ["", "Workspaces"] + table(by_space, total)
        out += ["", "Busiest hours"] + table(collections.Counter({"%02d:00" % h: n for h, n in by_hour.most_common(6)}), total)
        out += ["", "Days, from %02d:00" % DAY_STARTS] + ["  %s %8s" % (d, hours(s)) for d, s in sorted(by_day.items())[-7:]]

    state = {}
    for r in sorted((r for r in rows if r.get("habit") and "day" in r), key=lambda r: r["at"]):
        state[(r["habit"], r["day"])] = r["state"]
    names = sorted({h for h, _ in state})
    if names:
        out += ["", "Habits"]
        today = datetime.date.fromtimestamp(now)  # a tick carries the calendar day it was made for
        for name in names:
            marks = {d: s for (h, d), s in state.items() if h == name}
            streak, on = 0, today
            if marks.get(str(on)) not in (1, 3):
                on -= datetime.timedelta(days=1)
            while marks.get(str(on)) in (1, 3):
                streak, on = streak + 1, on - datetime.timedelta(days=1)
            out.append("  %-24s done %d, missed %d, frozen %d, streak %d" % (
                name[:24], sum(s == 1 for s in marks.values()), sum(s == 2 for s in marks.values()),
                sum(s == 3 for s in marks.values()), streak))

    tasks = [r for r in rows if "task" in r]
    if tasks:
        count = collections.Counter((r["kind"], r["task"]) for r in tasks)
        out += ["", "Tasks and entries"] + ["  %-10s %-7s %d" % (k, t, n) for (k, t), n in sorted(count.items())]
        done = [r["due"] for r in tasks if r["task"] == "done" and r["kind"] == "task" and r.get("due") is not None]
        if done:
            late = [-d for d in done if d < 0]
            out.append("  finished on the day or early: %d, late: %d%s" % (
                len(done) - len(late), len(late), " (median %d days)" % statistics.median(late) if late else ""))

    pages = collections.Counter()
    controls = collections.Counter()
    for r in rows:
        if "page" in r:
            pages[r["page"]] += r["seconds"]
        elif "action" in r:
            controls[r["action"] + (" " + r["detail"] if r.get("detail") else "")] += 1
    if pages:
        out += ["", "Pill pages, by time"] + table(pages, sum(pages.values()), 8, lambda n: "%d min" % round(n / 60))
    if controls:
        out += ["", "Pill controls, by use"] + table(controls, sum(controls.values()), 8, lambda n: str(n))
    return out


CHAT = {"Telegram", "WhatsApp", "Slack", "Mattermost", "Teams", "Microsoft Teams", "Messages", "Discord", "Signal",
        "Telegram Desktop", "Element", "NeoChat", "Vesktop", "teams-for-linux"}  # as Linux desktop files name them
BREAK = 5 * 60            # the record itself ends a stay after five minutes without input
LONG = 90 * 60            # a stretch without a break
LATE = 30 * 60            # use after midnight
BUSY = 60 * 60            # use within the two busiest hours
CHECKS = 6                # times an hour back to a chat app
REAL = 15 * 60            # a shorter stretch is a glance, so it neither starts nor ends a day
NEAR = 90                 # minutes within which start or stop times count as the same


def span(seconds):
    """Rounded to five minutes, in words."""
    h, m = divmod(5 * round(seconds / 300), 60)
    return " ".join(filter(None, ["%d h" % h if h else "", "%d min" % m if m or not h else ""]))


def usual(moments, need):
    """The largest group of clock times within NEAR minutes of each other: (its middle, its size)."""
    times = [datetime.datetime.fromtimestamp(t) for t in moments]
    minutes = sorted((t.hour - DAY_STARTS) % 24 * 60 + t.minute for t in times)
    groups = [[m for m in minutes if 0 <= m - first <= NEAR] for first in minutes]
    best = max(groups, key=len, default=[])
    return (int(statistics.median(best)), len(best)) if len(best) >= need else None


def clock(minutes):
    """Minutes since the day started, as a time rounded up to the half hour."""
    minutes = -(-minutes // 30) * 30 + DAY_STARTS * 60
    return "%02d:%02d" % (minutes // 60 % 24, minutes % 60)


def measure(stays):
    """What one day of (start, end, app) says."""
    stays.sort()
    d = day(stays[0][0])
    midnight = datetime.datetime.combine(d + datetime.timedelta(days=1), datetime.time()).timestamp()
    stretches, by_hour, checks, before = [], collections.Counter(), 0, None
    for start, end, app in stays:
        if stretches and start - stretches[-1][1] < BREAK:
            stretches[-1][1] = max(end, stretches[-1][1])
            if app in CHAT and before not in CHAT:
                checks += 1
        else:
            stretches.append([start, end])
        before = app
        while start < end:  # a stay can cross an hour
            edge = min(end, (int(start) // 900 + 1) * 900)  # quarters fit every time zone
            by_hour[datetime.datetime.fromtimestamp(start).hour] += edge - start
            start = edge
    used = sum(e - s for s, e, _ in stays)
    real = [x for x in stretches if x[1] - x[0] >= REAL]
    return {
        "used": used, "by_hour": by_hour, "checks": checks / (used / 3600) if used else 0,
        "late": sum(max(0, e - max(s, midnight)) for s, e, _ in stays),
        "longest": max(e - s for s, e in stretches),
        "start": real[0][0] if real else None, "stop": real[-1][1] if real else None,
    }


def hints(rows, now=None, days=7):
    """Habits worth a thought: [(id, name, why)], the most useful first.

    Looks at the last finished days with an hour of use or more. A habit needs four of
    them, and two thirds of all. An id never changes its meaning: dismissals are kept by id.
    """
    now = now or datetime.datetime.now().timestamp()
    today = day(now)
    first = today - datetime.timedelta(days=days)
    per = collections.defaultdict(list)
    for r in rows:
        if "app" in r and first <= day(r["at"] - r["seconds"]) < today:
            per[day(r["at"] - r["seconds"])].append((r["at"] - r["seconds"], r["at"], r["app"].lstrip("\u200e\u200f")))
    seen = {d: m for d, m in ((d, measure(s)) for d, s in per.items()) if m["used"] >= 3600}
    if len(seen) < 4:
        return []
    need = max(4, -(-2 * len(seen) // 3))
    of = lambda n: "on %d of %d days" % (n, len(seen))
    found = []

    late = [m["late"] for m in seen.values() if m["late"] >= LATE]
    if len(late) >= need:
        found.append(("late", "Stop by midnight", "You kept going past midnight %s, typically for %s" % (of(len(late)), span(statistics.median(late)))))
    long = [m["longest"] for m in seen.values() if m["longest"] >= LONG]
    if len(long) >= need:
        found.append(("breaks", "Take a break every 90 minutes", "You went 90 minutes or more without a 5-minute break %s. The longest was %s" % (of(len(long)), span(max(long)))))
    often = [m for m in seen.values() if m["checks"] >= CHECKS]
    if len(often) >= need:
        found.append(("chat", "Check chat at set times", "You went back to a chat app %d or more times an hour %s" % (CHECKS, of(len(often)))))
    windows = []
    for h in range(DAY_STARTS, 23):
        use = [m["by_hour"][h] + m["by_hour"][h + 1] for m in seen.values()]
        windows.append((sum(u >= BUSY for u in use), sum(use), h))
    n, _, h = max(windows)
    if n >= need:
        found.append(("busy", "No meetings %02d:00 to %02d:00" % (h, h + 2), "These are your busiest hours, with an hour or more of work " + of(n)))
    start = usual([m["start"] for m in seen.values() if m["start"]], need)
    if start:
        found.append(("start", "Start by " + clock(start[0]), "You began within the same 90 minutes " + of(start[1])))
    stop = usual([m["stop"] for m in seen.values() if m["stop"]], need)
    if stop and len(late) < need:  # past midnight, "late" already says it
        found.append(("stop", "Stop by " + clock(stop[0]), "You finished within the same 90 minutes " + of(stop[1])))
    morning = {day(r["at"] - r.get("seconds", 0)) for r in rows if r.get("page") in ("agenda", "calendar", "clock")
               and DAY_STARTS <= datetime.datetime.fromtimestamp(r["at"] - r.get("seconds", 0)).hour < 12} & set(seen)
    if len(morning) >= need:
        found.append(("plan", "Check Agenda in the morning", "You opened your plan before noon " + of(len(morning))))
    done = [r["due"] for r in rows if now - 14 * 86400 <= r["at"] <= now
            and r.get("task") == "done" and r.get("kind") == "task" and r.get("due") is not None]
    if len(done) >= 5 and sum(d >= 0 for d in done) * 100 >= 70 * len(done):
        found.append(("finish", "Finish tasks on their day", "%d of your last %d tasks were done on the day or early" % (sum(d >= 0 for d in done), len(done))))
    return found


if __name__ == "__main__":
    args, where = sys.argv[1:], None
    if "--folder" in args:
        where = args.pop(args.index("--folder") + 1)
        args.remove("--folder")
    if "--hints" in args:
        for i, n, w in hints(read(where)):
            print("%s\t%s\t%s" % (i, n, w))
        sys.exit(0)
    print("\n".join(report(read(where), int(args[0]) if args else 30)))
