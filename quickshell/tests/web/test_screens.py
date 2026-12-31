#!/usr/bin/env python3
"""Two monitors: one bar on each, one web pill, and what happens when one goes away.
Run with OUTPUTS=2."""
from shell import *
fi = FakeInput(); fi.move(300, 900); other = desk("--plain"); shell = start("--web")
check("the web pill is up", wait(lambda: state().get("ready"), 30)); time.sleep(3)
doctor = lambda *a: run("kscreen-doctor", *a).stdout
names = json.loads(doctor("-j"))["outputs"]; print([(o["name"], o["pos"], o["enabled"], o.get("priority")) for o in names])
shot("both"); check("only one web pill", len(procs("tests/web/probe.py")) == 1); first = state()["area"]
fi.move(1920 + 960, 10, 6); time.sleep(1); shot("second-hover"); check("the second monitor's bar is the native one", page() == "idle"); fi.move(300, 900); time.sleep(.8)
ipc("clipboard"); time.sleep(1.2); shot("shortcut"); check("a shortcut opens on the monitor in use", page() == "clipboard", page()); ipc("clipboard"); time.sleep(.5)
doctor("output.1.disable"); time.sleep(4); shot("one-left"); check("with its monitor gone the web pill moves", wait(lambda: state().get("ready") and not state()["hidden"], 10) and len(procs("tests/web/probe.py")) == 1)
ipc("launcher"); check("and still answers", wait(lambda: page() == "launcher", 6)); fi.key(ESC); fi.key(ESC); time.sleep(.5)
doctor("output.1.enable"); time.sleep(4); shot("back"); check("the monitor comes back", wait(lambda: state().get("ready"), 10) and len(procs("tests/web/probe.py")) == 1); ipc("tray"); time.sleep(1.2); shot("back-tray"); check("one page opens", page() == "tray", page())
os.killpg(shell.pid, signal.SIGTERM); time.sleep(1); check("nothing is left", not procs("probe.py")); finish()
