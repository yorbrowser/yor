#!/usr/bin/env python3
"""file_drag.py <file> <x> <y>: a small window over the others that a file is dragged out of, as from a file manager. real_keys.py drags it."""
import ctypes
import pathlib
import sys

gtk, gobject = ctypes.CDLL("libgtk-3.so.0"), ctypes.CDLL("libgobject-2.0.so.0")
for name in ("gtk_window_new", "gtk_event_box_new", "gtk_label_new"):
    getattr(gtk, name).restype = ctypes.c_void_p
uri = pathlib.Path(sys.argv[1]).resolve().as_uri().encode()
Give = ctypes.CFUNCTYPE(None, ctypes.c_void_p, ctypes.c_void_p, ctypes.c_void_p, ctypes.c_uint, ctypes.c_uint, ctypes.c_void_p)


@Give
def give(widget, context, selection, info, time, data):
    gtk.gtk_selection_data_set_uris(ctypes.c_void_p(selection), (ctypes.c_char_p * 2)(uri, None))


gtk.gtk_init(None, None)
window, box, label = (ctypes.c_void_p(made) for made in (gtk.gtk_window_new(1), gtk.gtk_event_box_new(), gtk.gtk_label_new(b"file")))  # GTK_WINDOW_POPUP
gtk.gtk_container_add(window, box)
gtk.gtk_container_add(box, label)
gtk.gtk_drag_source_set(box, 1 << 8, None, 0, 1 << 1)  # The first button, to copy.
gtk.gtk_drag_source_add_uri_targets(box)
gobject.g_signal_connect_data(box, b"drag-data-get", give, None, None, 0)
gtk.gtk_window_set_default_size(window, 80, 40)
gtk.gtk_window_move(window, int(sys.argv[2]), int(sys.argv[3]))
gtk.gtk_widget_show_all(window)
print("ok", flush=True)
gtk.gtk_main()
