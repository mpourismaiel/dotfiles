"""What the usage record says, in numbers.

Reads usage.jsonl and the dated files beside it, and prints totals for apps, workspaces,
hours of the day, habits, tasks and Pill pages. It only reads, and prints no titles.
usage: python3 hammerspoon/usage_report.py [days]
"""
import collections, datetime, glob, json, os, statistics, sys

FOLDER = os.path.expanduser("~/Library/Application Support/Pill")


def read(folder=FOLDER):
    rows = []
    for path in sorted(glob.glob(os.path.join(folder, "usage.jsonl*"))):
        with open(path, encoding="utf-8") as f:
            for line in f:
                try:
                    row = json.loads(line)
                except ValueError:
                    continue
                if isinstance(row, dict) and isinstance(row.get("at"), (int, float)):
                    rows.append(row)
    return rows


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
    out = ["Last %d days: %d rows, from %s" % (days, len(rows), datetime.date.fromtimestamp(min(r["at"] for r in rows)))]

    apps = [r for r in rows if "app" in r]
    if apps:
        total = sum(r["seconds"] for r in apps)
        by_app, by_space = collections.Counter(), collections.Counter()
        by_day, by_hour = collections.Counter(), collections.Counter()
        for r in apps:
            by_app[r["app"]] += r["seconds"]
            by_space[r.get("space", "no workspace")] += r["seconds"]
            start, end = r["at"] - r["seconds"], r["at"]
            by_day[datetime.date.fromtimestamp(end)] += r["seconds"]
            at = start
            while at < end:  # a stay can cross an hour
                edge = min(end, (int(at) // 3600 + 1) * 3600)
                by_hour[datetime.datetime.fromtimestamp(at).hour] += edge - at
                at = edge
        out += ["", "Apps, while the Mac was in use: %s" % hours(total)] + table(by_app, total)
        out += ["", "Workspaces"] + table(by_space, total)
        out += ["", "Busiest hours"] + table(collections.Counter({"%02d:00" % h: n for h, n in by_hour.most_common(6)}), total)
        out += ["", "Days"] + ["  %s %8s" % (d, hours(s)) for d, s in sorted(by_day.items())[-7:]]

    state = {}
    for r in sorted((r for r in rows if r.get("habit") and "day" in r), key=lambda r: r["at"]):
        state[(r["habit"], r["day"])] = r["state"]
    names = sorted({h for h, _ in state})
    if names:
        out += ["", "Habits"]
        today = datetime.date.fromtimestamp(now)
        for name in names:
            marks = {d: s for (h, d), s in state.items() if h == name}
            streak, day = 0, today
            if marks.get(str(day)) not in (1, 3):
                day -= datetime.timedelta(days=1)
            while marks.get(str(day)) in (1, 3):
                streak, day = streak + 1, day - datetime.timedelta(days=1)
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


def hints(rows, now=None, days=7):
    """Habits the record suggests: [(id, name, why)]. Needs 4 days of app data in the window."""
    now = now or datetime.datetime.now().timestamp()
    rows = [r for r in rows if now - 14 * 86400 <= r["at"] <= now]
    recent = [r for r in rows if r["at"] >= now - days * 86400]
    apps = [r for r in recent if "app" in r]
    day = lambda t: str(datetime.date.fromtimestamp(t))
    active = sorted({day(r["at"]) for r in apps})
    if len(active) < 4:
        return []
    need = max(4, -(-2 * len(active) // 3))
    found = []
    first = {}
    for r in apps:
        start = r["at"] - r["seconds"]
        d = day(start)
        first[d] = min(first.get(d, start), start)
    minutes = [(datetime.datetime.fromtimestamp(t).hour * 60 + datetime.datetime.fromtimestamp(t).minute) for t in first.values()]
    if len(minutes) >= need:
        minutes.sort()
        best = max(range(len(minutes)), key=lambda i: sum(0 <= m - minutes[i] <= 90 for m in minutes))
        group = [m for m in minutes if 0 <= m - minutes[best] <= 90]
        if len(group) >= need:
            end = max(group)
            end = -(-end // 30) * 30
            found.append(("start", "Start before %02d:%02d" % (end // 60 % 24, end % 60),
                          "You began on %d of %d days within 90 minutes" % (len(group), len(active))))
    morning = {day(r["at"]) for r in recent if r.get("page") in ("agenda", "calendar", "clock")
               and datetime.datetime.fromtimestamp(r["at"] - r.get("seconds", 0)).hour < 12}
    if len(morning) >= need:
        found.append(("plan", "Check Agenda in the morning", "You opened your plan before noon on %d days" % len(morning)))
    done = [r["due"] for r in rows if r.get("task") == "done" and r.get("kind") == "task" and r.get("due") is not None]
    if len(done) >= 5 and sum(d >= 0 for d in done) * 100 >= 70 * len(done):
        found.append(("finish", "Finish tasks on their day", "%d of your last %d tasks were done on the day or early" % (sum(d >= 0 for d in done), len(done))))
    per = collections.defaultdict(collections.Counter)
    for r in apps:
        per[r["app"]][day(r["at"] - r["seconds"])] += r["seconds"]
    heavy = sorted(((sum(1 for s in c.values() if s >= 1500), a) for a, c in per.items()), reverse=True)
    for n, app in [h for h in heavy if h[0] >= need][:2]:
        found.append(("app:" + app, "%s every day" % app, "Over 25 minutes on %d of %d days" % (n, len(active))))
    return found


if __name__ == "__main__":
    if "--hints" in sys.argv:
        for i, n, w in hints(read()):
            print("%s\t%s\t%s" % (i, n, w))
        sys.exit(0)
    print("\n".join(report(read(), int(sys.argv[1]) if len(sys.argv) > 1 else 30)))
