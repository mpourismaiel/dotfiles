#!/usr/bin/env python3
"""../../screenshots/check.sh inside rig.sh: every native pane is drawn without a window
on the running desktop. The pictures land in OUT/shot/out."""
import os
import subprocess
import sys
import time

os.makedirs("/tmp/repo")
os.symlink("/repo", "/tmp/repo/quickshell")
env = {**os.environ, "SHOT_DIR": "/out/shot", "SHOT_CONTACT_SHEETS": "0", "DBUS_SYSTEM_BUS_ADDRESS": os.environ["DBUS_SESSION_BUS_ADDRESS"]}
# Without these the panes report that a service is missing.
helpers = [subprocess.Popen(a, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL) for a in (["pipewire"], ["wireplumber"], ["python3", "/repo/tests/web/fakes.py", "/out/fakes.log"])]
time.sleep(2)
sys.exit(subprocess.run(["bash", "/tmp/repo/quickshell/screenshots/check.sh"], env=env).returncode)
