#!/usr/bin/env python3
"""Opens pages for a long time and watches memory, idle CPU and frame times.
usage: test_memory.py [rounds] — one round opens six pages. The default takes some two minutes."""
import sys
from kwin import *
rounds = int(sys.argv[1]) if len(sys.argv) > 1 else 40
PAGES = ["home", "calendar", "inbox", "windows", "tray", "menu"]
fi = FakeInput(); fi.move(300, 900); other = desk("--full"); p = Pill(); time.sleep(3)
def tree():
    kids = {}
    for l in subprocess.run(["ps", "-eo", "pid,ppid,comm"], capture_output=True, text=True).stdout.splitlines()[1:]:
        pid, up, name = l.split(None, 2); kids.setdefault(int(up), []).append((int(pid), name))
    out, todo = {p.p.pid: "host"}, [p.p.pid]
    while todo:
        for pid, name in kids.get(todo.pop(), []): out[pid] = name; todo.append(pid)
    return out
def pss():
    total = {}
    for pid, name in tree().items():
        try: total[name] = total.get(name, 0) + int(next(l for l in open(f"/proc/{pid}/smaps_rollup") if l.startswith("Pss:")).split()[1]) / 1024
        except OSError: pass
    return {**{k: round(v) for k, v in total.items() if v > 3}, "all": round(sum(total.values()))}
def ticks():
    n = 0
    for pid in tree():
        try: f = open(f"/proc/{pid}/stat").read().rsplit(")", 1)[1].split(); n += int(f[11]) + int(f[12])
        except OSError: pass
    return n
first = pss(); print("start", first, flush=True); marks = []
t = ticks(); time.sleep(20); idle = (ticks() - t) / os.sysconf("SC_CLK_TCK") / 20 * 100; print(f"idle cpu {idle:.2f} %", flush=True)
js("window.__f=[];(function f(t){__f.push(t);requestAnimationFrame(f)})(performance.now());0")
for page in PAGES: p.show(page, .8)
f = js("__f"); d = sorted(b - a for a, b in zip(f, f[1:])); print(f"frames {len(f)}, middle {d[len(d) // 2]:.1f} ms, 95th {d[int(len(d) * .95)]:.1f} ms, longest {d[-1]:.0f} ms", flush=True)
p.show("idle"); ask({"js": "location.href"})
for r in range(1, rounds + 1):
    for page in PAGES: p.show(page, .35); p.show("idle", .15)
    if r % max(1, rounds // 10) == 0: marks.append(pss()["all"]); print(r * len(PAGES), "pages", pss(), flush=True)
time.sleep(20); last = pss(); print("20 s later", last)
half = marks[len(marks) // 2]
check("it idles below 1 % of a processor", idle < 1, f"{idle:.2f}"); check("the middle frame is 60 a second", d[len(d) // 2] < 18)
check("the second half of the run adds less than 60 MB", last["all"] - half < 60, f"{half} MB, then {last['all']} MB"); check("no page was lost", not p.got("gone")); finish()
