# Using GObjects without Gtk4

The GObjects package wraps GLib, GObject, and Gio. Gtk4.jl loads it and makes it available as `Gtk4.GLib`, so if you use Gtk4 you don't need to install it separately. It can be used on its own for things like actions, settings, and the GLib main loop, though most if not all of this functionality is available in base Julia or widely-used pure-Julia packages. Its main purpose is to be the basis for packages that wrap another GObject-based libraries.

## Names

Many functions and types are exported, but some are not, including `start_main_loop`, `stop_main_loop`, `waitforsignal`, `set_state`, and `propertyinfo`. These must be qualified, as in `GObjects.start_main_loop()`. The name `GLib` is exported by Gtk4 for backwards compability but is not by GObjects.

## Main loop

Gtk4 starts the GLib main loop when it is loaded in an interactive session. GObjects never starts it automatically, because some packages that use GObjects, such as [Pango](https://github.com/JuliaGtk/Gtk4.jl/tree/main/Pango), do not require the main loop. As a result timeouts, idle callbacks, and other event sources do nothing until you start it:

```julia
using GObjects

GObjects.start_main_loop()

g_timeout_add(1000) do
    println("One second has passed")
    false   # don't repeat
end
```

In a script, keep Julia from exiting before the callbacks run by waiting on something, such as a `Condition`, and stop the main loop at the end. Julia may not exit while the loop is running.

```julia
using GObjects

GObjects.start_main_loop()

c = Condition()
g_timeout_add(1000) do
    println("One second has passed")
    notify(c)
    false
end

wait(c)
GObjects.stop_main_loop(true)
```

## Wrapping other libraries

[GI.jl](https://github.com/JuliaGtk/Gtk4.jl/tree/main/GI) can generate code that wraps other GObject-based libraries. The generated code records the `GType` and signals of each type by calling `register_g_type!`, `register_signals!`, and `register_signal_types!`. A package must define its own versions of these functions that store the information in its own dictionaries, and then pass the dictionaries to GObjects in `__init__`:

```julia
module MyLibrary

using GObjects

const _leaf_g_types = Dict{Type,Any}()
const _signal_names = Dict{Type,Vector{Symbol}}()
const _signal_types = Dict{Type,Dict{Symbol,Tuple{Any,Any}}}()

register_g_type!(T, f) = (_leaf_g_types[T::Type] = f; nothing)
register_signals!(T, names::Vector{Symbol}) = (_signal_names[T::Type] = names; nothing)
register_signal_types!(T, d::Dict{Symbol,Tuple{Any,Any}}) = (_signal_types[T::Type] = d; nothing)

# include generated code here

function __init__()
    GObjects.register_g_type_provider!(_leaf_g_types)
    GObjects.register_signal_provider!(_signal_names, _signal_types)
    gtype_wrapper_cache_init()   # defined by the generated code
    gboxed_cache_init()          # defined by the generated code
end

end
```

The versions of the `register_*!` functions exported by GObjects can't be used for this, because changes made to another package's dictionaries during precompilation are not saved. The [Pango](https://github.com/JuliaGtk/Gtk4.jl/tree/main/Pango) package is a complete example.
