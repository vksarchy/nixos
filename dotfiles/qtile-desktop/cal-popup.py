#!/usr/bin/env python3
# Installed as `cal-popup` by modules/qtile.nix (needs PyGObject + GTK3 typelibs).
"""Small calendar popup: week numbers, Monday first. Click the bar clock to toggle.
Closes on Escape or when it loses focus."""
import os, subprocess, sys

# Monday-first + ISO week numbers come from the locale GTK reads at startup
os.environ["LC_TIME"] = "en_GB.UTF-8"

# Toggle: if one is already open (tracked by a pid file), close it and exit
PIDFILE = os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "cal-popup.pid")
try:
    old = int(open(PIDFILE).read().strip())
    if old != os.getpid() and "cal-popup" in open(f"/proc/{old}/cmdline").read():
        os.kill(old, 15)
        sys.exit(0)
except (FileNotFoundError, ValueError, ProcessLookupError, PermissionError):
    pass
open(PIDFILE, "w").write(str(os.getpid()))

import gi
gi.require_version("Gtk", "3.0")
gi.require_version("Gdk", "3.0")
from gi.repository import Gtk, Gdk, GLib

win = Gtk.Window(type=Gtk.WindowType.TOPLEVEL)
import warnings; warnings.simplefilter("ignore")
win.set_wmclass("cal-popup", "cal-popup")
win.set_title("cal-popup")
win.set_decorated(False)
win.set_resizable(False)
win.set_keep_above(True)
win.set_skip_taskbar_hint(True)
win.set_type_hint(Gdk.WindowTypeHint.DIALOG)
win.set_border_width(10)

cal = Gtk.Calendar()
cal.set_property("show-week-numbers", True)
cal.set_property("show-heading", True)
cal.set_property("show-day-names", True)
win.add(cal)

win.connect("destroy", Gtk.main_quit)
# qtile may hand focus back to the window under the pointer right as we open
# (follow_mouse_focus). Re-take focus during the first half second, then close on focus loss.
_t0 = GLib.get_monotonic_time()
def _on_focus_out(*_a):
    if GLib.get_monotonic_time() - _t0 < 500_000:
        GLib.idle_add(win.present)
    else:
        Gtk.main_quit()
win.connect("focus-out-event", _on_focus_out)
win.connect("key-press-event", lambda w, e: Gtk.main_quit() if e.keyval == Gdk.KEY_Escape else None)
win.show_all()
Gtk.main()
try: os.remove(PIDFILE)
except OSError: pass
