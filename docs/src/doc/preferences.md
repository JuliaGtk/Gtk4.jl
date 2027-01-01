# Preference Settings

Here is a list of preferences that can be set using Preferences.jl. Each one belongs to a particular package, which determines the section of `LocalPreferences.toml` where it is stored:

| Preference | Package | Set using |
| :--- | :--- | :--- |
| `"EGL_vendorlib_dirs"` | Gtk4 | `Gtk4.set_EGL_vendorlib_dirs` |
| `"C_message_handling"` | GObjects | `GLib.suppress_C_messages`, `GLib.show_C_messages` |
| `"uv_loop_integration"` | GObjects | `GLib.set_uv_loop_integration` |
| `"libdir"` | GObjects | `GLib.set_libdir` |

All of them take effect after Julia is restarted.

!!! note "Upgrading from earlier versions"
    In versions of Gtk4.jl that included GLib as a submodule, all of these preferences belonged to Gtk4. Values of the GObjects preferences stored in the `[Gtk4]` section of `LocalPreferences.toml` are ignored. Set them again using the functions above or move them to a `[GObjects]` section.

## EGL directories (Linux & Wayland)

GTK4 has a few different rendering backends, and by default on Linux it uses one based on OpenGL. Gtk4.jl uses JLL based libraries rather than the ones that come with your Linux distribution, and on Wayland, unfortunately, unless you tell `libglvnd_jll` where to find libEGL, it will be unable to find an OpenGL provider. As a result, on Wayland a Cairo-based fallback backend will be used. This may work fine for you, but it means that `GtkGLArea` will not work. We can tell `libglvnd_jll` where to find libEGL by setting the environment variable `__EGL_VENDOR_LIBRARY_DIRS`. See [here](https://gitlab.freedesktop.org/glvnd/libglvnd/-/blob/master/src/EGL/icd_enumeration.md) for details.

You can point `libglvnd_jll` to a libEGL location using the preference `"EGL_vendorlib_dirs"`:
```julia
using Gtk4
Gtk4.set_EGL_vendorlib_dirs("/usr/share/glvnd/egl_vendor.d")
[ Info: Setting will take effect after restarting Julia.
```
where "/usr/share/glvnd/egl_vendor.d" is a typical location for Mesa's libEGL (this should be modified if it's somewhere else on your distribution). Other vendor-provided libraries may be in other locations, and a colon-separated list of directories can be used for that situation. **Note that this has only been tested for the Mesa-provided libEGL on Fedora and Ubuntu.**

## Message handling

Informational messages, warnings, and critical warnings can be emitted by the C libraries and show up in the Julia REPL. In many cases these are unavoidable or at least pretty harmless. The function `Gtk4.GLib.suppress_C_messages()` sets the preference `"C_message_handling"` to `"suppress_all"`, allowing you to prevent the appearance of these messages. They are instead added to an internal buffer `Gtk4.GLib.C_message_buffer`. This can be turned off using `Gtk4.GLib.show_C_messages()`.

For more sophisticated message handling you can provide your own message handler function using `Gtk4.GLib.set_log_writer_func`.

## UV loop integration

GTK relies on an event loop (provided by GLib) to process and handle mouse and keyboard events, while Julia relies on its own event loop (provided by libuv) for IO, timers, etc. Interactions between these event loops can cause REPL lag and can interfere with multithreading performance. Explicit integration of the two loops by creating a libuv event source in the GLib main loop is currently [disabled](https://github.com/JuliaGraphics/Gtk.jl/pull/630) because it caused [slowdowns in multithreaded code](https://github.com/JuliaGraphics/Gtk.jl/issues/503). On some Macs, unfortunately, [REPL lag](https://github.com/JuliaGtk/Gtk4.jl/issues/23) occurs without this explicit integration (explicit in the sense that libuv can insert events in the GLib main loop through its own GSource).

By default, explicit GLib loop integration is only turned on on Macs in an interactive session. You can override this using the preference `"uv_loop_integration"`. If it's set to "enabled", the libuv GSource will be created. If it's set to "disabled", the libuv GSource will not be created, even on Macs in an interactive session. The setting "auto" uses the default behavior. The functions `GLib.set_uv_loop_integration` and `GLib.get_uv_loop_integration` can be used to set and get the preference.

## Library location

By default, Gtk4.jl and GObjects use libraries provided by JLL packages. The GObjects preference `"libdir"` is a directory from which to load the libraries instead, and it is also used by Gtk4.jl to find GTK. It can be set using `GLib.set_libdir`. The library file names are those used on Linux, and the libraries should be compatible with the versions used to generate Gtk4.jl's code.
