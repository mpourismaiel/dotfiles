#!/usr/bin/python3
"""A stand-in for "another app" under the Pill. It logs what reaches it."""
import json, sys, time
import gi
gi.require_version("Gtk", "3.0")
from gi.repository import Gtk, Gdk
import cairo
log = open(sys.argv[1], "a", buffering=1)
def say(**k): log.write(json.dumps({"t": round(time.monotonic(), 3), **k}) + "\n")
w = Gtk.Window(title="Other app"); w.set_decorated(False); w.fullscreen() if "--full" in sys.argv else w.maximize()
d = Gtk.DrawingArea(); d.set_can_focus(True)
def draw(a, c):
    W, H = a.get_allocated_width(), a.get_allocated_height()
    g = cairo.LinearGradient(0, 0, W * .5, H); g.add_color_stop_rgb(0, .58, .65, .71); g.add_color_stop_rgb(1, .37, .42, .47); c.set_source(g); c.paint()
    c.set_source_rgba(1, 1, 1, .5); c.set_font_size(15)
    for i in range(0, H, 40): c.move_to(24, i + 24); c.line_to(W - 24, i + 24); c.set_line_width(.5); c.stroke(); c.move_to(28, i + 20); c.show_text("Other app, line %d" % (i // 40))
d.connect("draw", draw)
w.add(d); w.add_events(Gdk.EventMask.BUTTON_PRESS_MASK | Gdk.EventMask.KEY_PRESS_MASK); d.add_events(Gdk.EventMask.BUTTON_PRESS_MASK)
d.connect("button-press-event", lambda _, e: say(click=[round(e.x), round(e.y)]))
w.connect("key-press-event", lambda _, e: say(key=Gdk.keyval_name(e.keyval)))
w.connect("focus-in-event", lambda *a: say(focus=True)); w.connect("focus-out-event", lambda *a: say(focus=False))
w.show_all(); Gtk.main()
