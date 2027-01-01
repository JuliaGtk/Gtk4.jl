# Julia interface to Pango

Wraps [libpango](https://docs.gtk.org/Pango/) and [libpangocairo](https://docs.gtk.org/PangoCairo/) using GObject introspection, along with the GObject types of [libcairo-gobject](https://www.cairographics.org/) (in the `Pango.Cairo` submodule). Built on [GObjects.jl](../GObjects) and used by [Gtk4.jl](https://github.com/JuliaGtk/Gtk4.jl). Documentation can be found [here](https://juliagtk.github.io/Gtk4.jl/dev/).

## Example

The central type is `PangoLayout`, which arranges text into lines:

```julia
using Pango

layout = PangoLayout(PangoContext(Pango.default_font_map()))
Pango.font_description(layout, PangoFontDescription("Sans Bold 12"))
Pango.width(layout, 100 * Pango.SCALE)      # wrap at 100 device units
Pango.alignment(layout, Pango.Alignment_CENTER)
Pango.text(layout, "Naïve café, and some more words to wrap")

width, height = size(layout)                # in Pango units
width, height = Pango.pixel_size(layout)    # in device units

for (; line, baseline, logical) in Pango.lines(layout)
    println(Pango.start_index(line), ": baseline at ", baseline / Pango.SCALE)
end
```

Use `Pango.markup` instead of `Pango.text` to set text that contains [markup](https://docs.gtk.org/Pango/pango_markup.html). To draw a layout, create it with `PangoLayout(cr)`, where `cr` is a `Pango.Cairo.cairoContext`, and call `Pango.show_layout(cr, layout)`.

## Conventions

- **Units.** Unless noted otherwise, positions and sizes are integers in Pango units. There are 1024 (`Pango.SCALE`) Pango units in a device unit, which is a pixel for most surfaces. Font sizes are in 1/1024 of a point.
- **Text indices.** Positions in text, such as `Pango.start_index(line)`, are 0-based byte offsets into the UTF-8 text. Add 1 to get a Julia string index.
- **Names.** Types are exported, while functions and enums are not and must be qualified, as in `Pango.text`. A property has a function of the same name: `Pango.width(layout)` returns the width and `Pango.width(layout, w)` sets it.
- **Other functions.** The rest of libpango is available through generated wrappers in `Pango.G_`, for example `Pango.G_.index_to_pos(layout, 0)`. These follow the C functions closely.
