#!/usr/bin/env python3
"""webhost.py with a socket for tests: ask a question in the page, or read its state.

Only for rig.sh. The real host has no such door, and this file is never deployed.
"""
import json
import os
import socket
import sys
import threading

sys.path.insert(0, os.path.join(os.path.dirname(os.path.realpath(__file__)), "../../pill"))
import webhost  # noqa: E402
from gi.repository import GLib, Gtk  # noqa: E402

if not os.path.exists("/repo/tests/web/rig.sh"):
    sys.exit("probe.py only runs inside rig.sh")
lines = webhost.Lines()
if "notch" in sys.argv:  # As on a MacBook, to see that the shared pages still go around a camera.
    webhost.BAR = 37

    def around(self, fit=None):
        bar = self.picked.closed if self.page == "idle" else self.picked.open
        return bar, self.across(self.ui.geometry(self.page, bar, self.picked.look, self.area, 37, self.ui.camera, fit))
    webhost.Host.geometry = around


def answer(client, q):
    def done(x):
        client.sendall((json.dumps(x) + "\n").encode())
        client.close()
    h = lines.host
    if "js" in q:
        def got(view, result):
            try:
                done(json.loads(view.evaluate_javascript_finish(result).to_json(0) or "null"))
            except GLib.Error as e:
                done({"error": str(e)})
        h.view.evaluate_javascript(q["js"], -1, None, None, None, got)
    elif "stop" in q:
        h.view.terminate_web_process()
        done(True)
    else:
        done({"page": h.page, "ready": h.ready, "surface": h.surface, "rects": h.limit(h.rects), "sent": h.rects, "area": h.area, "hidden": h.hidden, "crashes": len(h.crashed),
              "active": h.win.is_active(), "size": [h.win.get_allocated_width(), h.win.get_allocated_height()], "timers": list(h.timers)} if h else {})
    return False


def serve():
    k = socket.socket(socket.AF_UNIX)
    path = "/tmp/probe.sock"
    if os.path.exists(path):
        os.remove(path)
    k.bind(path)
    k.listen(4)
    while True:
        client, _ = k.accept()
        GLib.idle_add(answer, client, json.loads(client.makefile().readline()))


threading.Thread(target=serve, daemon=True).start()
GLib.set_prgname("pill-web")
Gtk.init_check(None)
Gtk.main()
