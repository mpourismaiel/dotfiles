"""The real Pill in rig.sh: an installed copy in the empty home, run-pill.sh and qs.

The copy starts probe.py in place of webhost.py, so a test can look into the page."""
import signal
from kwin import *
HOME = os.environ["HOME"]; LIVE = HOME + "/.config/quickshell/"; PILL = LIVE + "pill"

def put(path, text, mode=0o644):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f: f.write(text)
    os.chmod(path, mode)
def run(*args, **kw): return subprocess.run(args, capture_output=True, text=True, timeout=30, **kw)
def ipc(name, *args): return run("qs", "ipc", "-p", PILL + "/init.qml", "call", "pill", name, *args)
def background(log, *args, **kw): return subprocess.Popen(args, stdout=open(OUT + log, "a"), stderr=subprocess.STDOUT, start_new_session=True, **kw)
def procs(part): return [int(l.split()[0]) for l in run("ps", "-eo", "pid,args").stdout.splitlines() if part in l and "ps -eo" not in l]
page = lambda: state().get("page")
text = lambda: js("document.querySelector('main').innerText")
def start(*args):
    p = background("qs.log", "sh", PILL + "/run-pill.sh", *args); wait(lambda: ipc("nothing").stderr.find("No running") < 0 and procs("qs -p"), 15); return p

os.makedirs(LIVE); run("sh", "/repo/pill/copy-pill.sh", PILL)
run("chmod", "-R", "u+w", LIVE)
# The home folder: what deploy.sh would put there, with the door for tests.
put(PILL + "/webhost.py", "import os, sys\nos.execv('/usr/bin/python3', ['python3', '/repo/tests/web/probe.py'])\n")
os.environ["PATH"] = HOME + "/bin:" + os.environ["PATH"]; os.environ["DBUS_SYSTEM_BUS_ADDRESS"] = os.environ["DBUS_SESSION_BUS_ADDRESS"]
