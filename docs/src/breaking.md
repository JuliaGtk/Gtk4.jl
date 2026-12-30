# Breaking changes

This page lists changes that may require updating code written for an earlier version of Gtk4.jl.

## Next breaking release

### Flags are no longer equal to integers

Flags such as `Gtk4.ModifierType_CONTROL_MASK` can no longer be compared with integers using `==` and `!=`.

!!! warning
    Code that does this does not throw an error. A flag and an integer are now simply never equal, so `flags == 0` is always `false` and `flags & mask != 0` is always `true`.

Here is how to rewrite such comparisons:

| Old code | New code |
|:---------|:---------|
| `flags == 0` | `iszero(flags)` |
| `flags != 0` | `!iszero(flags)` |
| `flags & mask != 0` | `!iszero(flags & mask)`, or `mask in flags` if `mask` is a single flag |
| `flags & mask == 0` | `iszero(flags & mask)`, or `!(mask in flags)` if `mask` is a single flag |
| `flags == 5` | `Integer(flags) == 5` |

If `mask` combines several flags, `mask in flags` tests whether all of them are set, while `!iszero(flags & mask)` tests whether any of them is set.

Comparing two flags of the same type, as in `flags & mask == mask`, still works. Enums, such as `Gtk4.Orientation_VERTICAL`, are not affected.

To find comparisons that need to be rewritten, temporarily add the following to your code. It makes them throw an error when they run:

```julia
using Gtk4
Base.:(==)(x::Gtk4.GLib.BitFlag, y::Integer) = error("comparing the flag $x with an integer")
Base.:(==)(x::Integer, y::Gtk4.GLib.BitFlag) = error("comparing the flag $y with an integer")
```

### Flags read from properties and passed to signal handlers are no longer integers

Reading a property that holds flags, as in `binding.flags`, now returns the flag type (here `GLib.BindingFlags`) instead of an integer. The same is true of the arguments of signal handlers connected using `signal_connect(f, object, signal)`, like the `state` argument of "key-pressed", which is now a `Gtk4.ModifierType`.

| Old code | New code |
|:---------|:---------|
| `GLib.BindingFlags(binding.flags)` | `binding.flags` |
| `binding.flags & 2 != 0` | `GLib.BindingFlags_SYNC_CREATE in binding.flags` |
| `state == 4` | `state == Gtk4.ModifierType_CONTROL_MASK` |

To get the integer, use `Integer(binding.flags)`.

Using an integer mask with a `ModifierType` still works and gives an integer, so handlers that use `Gtk4.ModifierType(state & Gtk4.MODIFIER_MASK)` do not need to be changed.

Handlers connected using functions like `Gtk4.on_key_pressed` also receive the flag type. If the handler declares the type of such an argument as an integer, as in `state::UInt32`, remove the declaration or use the flag type. `GLib.signal_argument_types` gives the flag type too.

Handlers connected using `signal_connect` with explicit argument types receive the types given.

### Enums read from properties and passed to signal handlers are no longer integers

Reading a property that holds an enum, as in `widget.halign`, now returns the enum type (here `Gtk4.Align`) instead of an integer. The same is true of the arguments of signal handlers connected using `signal_connect(f, object, signal)`.

Most code does not need to be changed. Unlike flags, enums can still be compared with integers, so both `widget.halign == Gtk4.Align_CENTER` and `widget.halign == 3` work.

However, an enum is not an `Integer`. Convert it using `Integer(widget.halign)` before using it as an array index or passing it to a function that requires an `Integer`. Enums are also printed differently, as `Align_CENTER` rather than `3`.

As with flags, handlers connected using functions like `Gtk4.on_move_focus` also receive the enum type, while those connected using `signal_connect` with explicit argument types receive the types given.

Two things depend on which version of the CEnum package is installed. Other packages in your environment may hold it at version 0.5, where they do not work:

  * converting to the enum type, as in `Gtk4.Align(widget.halign)`. Remove the conversion, or use `Gtk4.Align(Integer(widget.halign))`, which works with any version.
  * looking up an enum in a `Dict` or `Set` that contains integers. Use `Integer(widget.halign)` as the key instead.

### Invalid signal names, property names, and indices throw errors

These operations used to print a warning at most. They now throw an `ArgumentError`:

  * connecting to or emitting a signal that the object does not have. `signal_connect` used to return 0.
  * getting or setting a property that the object does not have, including through keyword arguments of constructors.
  * getting a property using `get_gtk_property(object, name, T)` when its type cannot be converted to `T`. This used to return a default value, such as 0.
  * setting a property that is read-only, that can only be set when the object is constructed, or that has a type `value` cannot be converted to.
  * using `on_notify`, or connecting to "notify::property", with a property that the object does not have.

Using an index that is out of range with a `GListStore`, `GListModel`, `GtkStringList`, or `GList` now throws a `BoundsError`. Getting an element of a `GListStore`, `GListModel`, or `GtkStringList` used to return `nothing`, so replace code like `model[i] === nothing` with a comparison of `i` and `length(model)`.

### `using Gtk4.GLib` makes fewer names available

`Gtk4.GLib` no longer exports names that are mainly needed for wrapping other libraries or for low-level code:

  * enum and flags types, such as `BindingFlags` and `FileType`
  * types whose names end in `Leaf`, such as `GSimpleActionLeaf`
  * types for low-level code, such as `GValue`, `GType`, `GParamSpec`, `GError`, `GList`, and `GTypeInfo`, along with C callback types, such as `GSourceFunc`
  * functions used by generated code, such as `check_err`, `gobject_ref`, and `nothing_to_null`

If this causes an `UndefVarError`, add the prefix `GLib.`, as in `GLib.GValue`, or import the name:

```julia
using Gtk4.GLib: GValue
```

Names exported by Gtk4 itself are not affected. Packages that contain code generated by GI.jl have to import the names that it uses, as described in [Using GObjects without Gtk4](howto/gobjects.md#Wrapping-other-libraries).

### Property functions are no longer in `Gtk4.GLib`

`get_gtk_property`, `set_gtk_property!`, and `gtk_propertynames` are now defined and exported by Gtk4, so code that has `using Gtk4` does not need to be changed. They are no longer available through `Gtk4.GLib`, where they have new names:

| Old code | New code |
|:---------|:---------|
| `GLib.get_gtk_property` | `Gtk4.get_gtk_property` or `GLib.get_gobject_property` |
| `GLib.set_gtk_property!` | `Gtk4.set_gtk_property!` or `GLib.set_gobject_property!` |
| `GLib.gtk_propertynames` | `Gtk4.gtk_propertynames` or `GLib.gobject_property_names` |

### Interface wrappers are equal to the objects they wrap

An interface wrapper, such as `GLib.GAction(object)`, now compares equal to `object` using `==` and `isequal`, and it has the same hash. As a result, an object and its interface wrappers count as the same key in a `Dict` and as the same element in a `Set`. To tell them apart, use `===`.
