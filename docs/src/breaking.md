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

Flags are plain integers when they are read from a property, as in `binding.flags`, or passed to a signal handler, like the `state` argument of "key-pressed". Convert them to the flag type before comparing them with a flag:

| Old code | New code |
|:---------|:---------|
| `binding.flags == GLib.BindingFlags_SYNC_CREATE` | `GLib.BindingFlags(binding.flags) == GLib.BindingFlags_SYNC_CREATE` |
| `state == Gtk4.ModifierType_CONTROL_MASK` | `Gtk4.ModifierType(state & Gtk4.MODIFIER_MASK) == Gtk4.ModifierType_CONTROL_MASK` |

Comparing two flags of the same type, as in `flags & mask == mask`, still works. Enums, such as `Gtk4.Orientation_VERTICAL`, are not affected.

To find comparisons that need to be rewritten, temporarily add the following to your code. It makes them throw an error when they run:

```julia
using Gtk4
Base.:(==)(x::Gtk4.GLib.BitFlag, y::Integer) = error("comparing the flag $x with an integer")
Base.:(==)(x::Integer, y::Gtk4.GLib.BitFlag) = error("comparing the flag $y with an integer")
```
