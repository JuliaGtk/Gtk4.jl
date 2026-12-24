# Julia interface to GObject-based libraries

This package wraps [libglib](https://docs.gtk.org/glib/), [libgobject](https://docs.gtk.org/gobject/), and [libgio](https://docs.gtk.org/gio/).

This package primarily exists to support [Gtk4.jl](https://github.com/JuliaGtk/Gtk4.jl) but it can be used in conjunction with [GI.jl](https://github.com/JuliaGtk/Gtk4.jl/tree/main/GI) to wrap other GObject-based libraries.

If you use Gtk4.jl, you already have this package: it is available as `Gtk4.GLib`.

## Installation

```julia
using Pkg
Pkg.add("GObjects")
```

## Example

```julia
using GObjects

GObjects.start_main_loop()

action = GSimpleAction("greet")
signal_connect(action, "activate") do a, parameter
    println("Hello from ", a.name)
end
GObjects.activate(action)

g_timeout_add(1000) do
    println("One second has passed")
    false   # don't repeat
end
```

Unlike Gtk4.jl, this package does not start the GLib main loop automatically in interactive sessions. Timeouts and other event sources do nothing until you call `GObjects.start_main_loop()`. In a script, call `GObjects.stop_main_loop(true)` at the end so that Julia can exit.

## Documentation

Documentation is part of the Gtk4.jl manual:

- [Using GObjects without Gtk4](https://juliagtk.github.io/Gtk4.jl/dev/howto/gobjects/)
- Reference for [GLib](https://juliagtk.github.io/Gtk4.jl/dev/doc/GLib_reference/), [GObject](https://juliagtk.github.io/Gtk4.jl/dev/doc/GObject_reference/), and [Gio](https://juliagtk.github.io/Gtk4.jl/dev/doc/Gio_reference/)

