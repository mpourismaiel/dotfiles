#!/usr/bin/python3
"""A made-up app: app.py <app id> <title>. Lines on stdin: new <title>, title <text>, close, full."""
import sys
import gi
gi.require_version("Gtk", "3.0")
from gi.repository import GLib, Gtk
GLib.set_prgname(sys.argv[1]); Gtk.init([]); wins = []
def new(title):
    w = Gtk.Window(title=title); w.set_default_size(500, 300); w.connect("destroy", lambda *_: wins.remove(w)); wins.append(w); w.show_all()
def line(*_):
    said = sys.stdin.readline()
    if not said: Gtk.main_quit(); return False
    verb, _, rest = said.strip().partition(" ")
    if verb == "new": new(rest)
    if verb == "title" and wins: wins[-1].set_title(rest)
    if verb == "close" and wins: wins[-1].destroy()
    return True
new(sys.argv[2]); GLib.io_add_watch(0, GLib.IOCondition.IN | GLib.IOCondition.HUP, line); Gtk.main()
