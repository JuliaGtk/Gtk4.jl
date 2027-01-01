module Pango

using GObjects
using GObjects: GBoxed, gobject_ref, GType
const GLib = GObjects

# Generated code registers its GType/signal metadata in this package's own
# registries, which are handed to GObjects from `__init__`: see the comment on
# `GObjects._g_type_providers`. The functions of the same names in GObjects cannot
# be used for this, so they must not be imported here.
const _leaf_g_types = Dict{Type,Any}()
const _signal_names = Dict{Type,Vector{Symbol}}()
const _signal_types = Dict{Type,Dict{Symbol,Tuple{Any,Any}}}()

register_g_type!(T, f) = (_leaf_g_types[T::Type] = f; nothing)
register_signals!(T, names::Vector{Symbol}) = (_signal_names[T::Type] = names; nothing)
register_signal_types!(T, d::Dict{Symbol,Tuple{Any,Any}}) = (_signal_types[T::Type] = d; nothing)

@static if GObjects.libdir == ""
    using Glib_jll
    using Pango_jll: Pango_jll, libpango, libpangocairo
else
    const libpango = joinpath(GObjects.libdir, "libpango-1.0.so")
    const libpangocairo = joinpath(GObjects.libdir, "libpangocairo-1.0.so")
end

import Base: convert, eltype, length, getindex, iterate, unsafe_convert
import CEnum: @cenum, CEnum
import BitFlags: @bitflag

include("gen/pango_consts")
include("bitfields.jl")
include("gen/pango_structs")
include("layout_line.jl")

include("Cairo.jl")

include("gen/pangocairo_structs")

using .Cairo

module G_

import Base: copy

using GObjects
using GObjects: libglib, libgobject, libgio
using GObjects: check_err, convert_if_not_null, err_buf, GError, Maybe, nothing_to_null,
    string_or_nothing
const GLib = GObjects
using ..Pango
using ..Pango: libpango, libpangocairo
using ..Pango.Cairo

GObjects.import_enum_types(@__MODULE__, Pango, Pango.Cairo)

include("gen/pango_methods")
include("gen/pango_functions")

include("gen/pangocairo_methods")
include("gen/pangocairo_functions")

end

# define accessor methods
let skiplist = [:length, :size, # extend or shadow Base functions with a different meaning
            :set_fields, # `get_set_fields` is a getter, but this name reads like a setter
            :family_static, :features_static, :variations_static, # C keeps a pointer to the string, which Julia may free
            :lines, :lines_readonly] # the returned list borrows from the layout; `lines` is defined below
    for func in filter(x->startswith(string(x),"get_"),Base.names(G_,all=true))
        ms=methods(getfield(Pango.G_,func))
        v=Symbol(string(func)[5:end])
        v in skiplist && continue
        for m in ms
            GObjects.isgetter(m) || continue
            eval(GObjects.gen_getter(func,v,m))
        end
    end

    for func in filter(x->startswith(string(x),"set_"),Base.names(G_,all=true))
        ms=methods(getfield(Pango.G_,func))
        v=Symbol(string(func)[5:end])
        v in skiplist && continue
        for m in ms
            GObjects.issetter(m) || continue
            eval(GObjects.gen_setter(func,v,m))
        end
    end
end

function __init__()
    GObjects.register_g_type_provider!(_leaf_g_types)
    GObjects.register_signal_provider!(_signal_names, _signal_types)

    # check that libpango is compatible with what the GI generated code expects
    vercheck = G_.version_check(VERSION_MAJOR,VERSION_MINOR,0)
    if vercheck !== nothing
        @warn "Pango version check failed: $vercheck"
    end
    gtype_wrapper_cache_init()
    gboxed_cache_init()
end

# free elements of lists returned by Pango
GObjects.free_element(::Type{_PangoAttribute}, x::Ptr) =
    ccall(("pango_attribute_destroy", libpango), Nothing, (Ptr{_PangoAttribute},), x)
GObjects.free_element(::Type{_PangoItem}, x::Ptr) =
    ccall(("pango_item_free", libpango), Nothing, (Ptr{_PangoItem},), x)
GObjects.free_element(::Type{_PangoGlyphItem}, x::Ptr) =
    ccall(("pango_glyph_item_free", libpango), Nothing, (Ptr{_PangoGlyphItem},), x)

# The `public` keyword is a syntax error in Julia 1.10.
if VERSION >= v"1.11"
    # functions, including accessors for layouts, lines, contexts, and font descriptions, families and faces
    eval(Expr(:public, :G_, :Cairo, :SCALE,
        :default_font_map, :font_size, :lines, :markup, :runs, :show_layout, :text,
        :absolute_size, :alignment, :attributes, :auto_dir, :base_dir, :base_gravity, :baseline,
        :character_count, :color, :context, :ellipsize, :extents, :face_name, :family, :features,
        :font_description, :font_map, :gravity, :gravity_hint, :height, :indent, :justify,
        :justify_last_line, :language, :line_count, :line_spacing, :matrix, :name, :pixel_extents,
        :pixel_size, :round_glyph_positions, :single_paragraph_mode, :size_is_absolute, :spacing,
        :start_index, :stretch, :style, :tabs, :unknown_glyphs_count, :variant, :variations,
        :weight, :width, :wrap))
    # enums used by those accessors
    for T in (Alignment, Direction, EllipsizeMode, FontColor, Gravity, GravityHint, Stretch, Style,
              Variant, Weight, Width, WrapMode)
        eval(Expr(:public, nameof(T), Symbol.(instances(T))...))
    end
end

"""
    PangoContext(fm::PangoFontMap)

Create a context, which holds the settings shared by the layouts made from it, such as the font
map, the default font and the language.

`context[fd::PangoFontDescription]` loads the font that is the closest match to `fd`, or returns
`nothing` if there is none.

See also [`Pango.default_font_map`](@ref).
"""
PangoContext

"""
    PangoLayout(context::PangoContext)
    PangoLayout(cr::cairoContext)

Create an empty layout, which arranges text into lines. Set its contents with
[`Pango.text`](@ref) or [`Pango.markup`](@ref), measure it with `size` or [`Pango.lines`](@ref),
and draw it with [`Pango.show_layout`](@ref).

A layout created from a `cairoContext` uses the default font map, with the resolution and
transformation of `cr`.

Other properties, such as `font_description`, `width`, `alignment` and `wrap`, have functions of the
same name: `Pango.width(layout)` returns the width and `Pango.width(layout, w)` sets it. Widths and
heights are in Pango units, which are 1/1024 of a device unit.

# Examples

```julia
layout = PangoLayout(PangoContext(Pango.default_font_map()))
Pango.font_description(layout, PangoFontDescription("Sans 12"))
Pango.width(layout, 200 * Pango.SCALE)
Pango.text(layout, "Some text to wrap")
```
"""
PangoLayout

"""
    PangoFontDescription()
    PangoFontDescription(str::AbstractString)

Describe a font by its family, style, weight, size and other properties. Properties that are not
given are left unset.

`str` has the form `"[FAMILY-LIST] [STYLE-OPTIONS] [SIZE]"`, for example `"Sans Bold Italic 12"`,
with the size in points. Words that are not recognized as options are taken to be part of the
family name, so no error is thrown for a misspelled option. See the
[Pango documentation](https://docs.gtk.org/Pango/type_func.FontDescription.from_string.html) for
the full syntax.

Properties such as `family`, `style` and `weight` have functions of the same name:
`Pango.weight(fd)` returns the weight and `Pango.weight(fd, w)` sets it. For the size, see
[`Pango.font_size`](@ref).
"""
PangoFontDescription

"""
    Pango.default_font_map()

Return the default `PangoFontMap`, which gives access to the fonts installed on the system.

A font map is a collection of font families (`PangoFontFamily`), and a family is a collection of
font faces (`PangoFontFace`). Both can be indexed and iterated over.

# Examples

```julia
fm = Pango.default_font_map()
[Pango.name(family) for family in fm]
```
"""
default_font_map() = G_.font_map_get_default()
length(fm::PangoFontMap) = length(GListModel(fm))
getindex(fm::PangoFontMap, i::Integer) = getindex(GListModel(fm),i)
iterate(fm::PangoFontMap, i=0) = iterate(GListModel(fm), i)
eltype(::Type{<:PangoFontMap}) = PangoFontFamily
Base.keys(fm::PangoFontMap) = 1:length(fm)
Base.firstindex(fm::PangoFontMap) = 1
Base.lastindex(fm::PangoFontMap) = length(fm)

length(ff::PangoFontFamily) = length(GListModel(ff))
getindex(ff::PangoFontFamily, i::Integer) = getindex(GListModel(ff),i)
iterate(ff::PangoFontFamily, i=0) = iterate(GListModel(ff), i)
eltype(::Type{<:PangoFontFamily}) = PangoFontFace
Base.keys(ff::PangoFontFamily) = 1:length(ff)
Base.firstindex(ff::PangoFontFamily) = 1
Base.lastindex(ff::PangoFontFamily) = length(ff)

PangoFontDescription(s::AbstractString) = G_.font_description_from_string(s)
Base.show(io::IO, pfd::PangoFontDescription) = print(io, "PangoFontDescription(\"" * G_.to_string(pfd) * "\")")

"""
    ==(a::PangoFontDescription, b::PangoFontDescription)

Return `true` if `a` and `b` describe the same font. Family names are compared ignoring case,
and a field that is not set is equal to one set to its default value.

`hash` is consistent with `==`, so a font description can be used as a `Dict` key. Do not
modify a font description while it is used as a key.
"""
Base.:(==)(a::PangoFontDescription, b::PangoFontDescription) = G_.equal(a, b)
Base.hash(fd::PangoFontDescription, h::UInt) = hash(G_.hash(fd), hash(:PangoFontDescription, h))

"""
    Pango.font_size(fd::PangoFontDescription)
    Pango.font_size(fd::PangoFontDescription, n::Integer)

Get or set the font size of `fd`, in units of 1/1024 point. The size is 0 if it has not been
set.

If `Pango.size_is_absolute(fd)` is `true`, the value returned is in units of 1/1024 device
unit instead. Use `Pango.absolute_size(fd, n)` to set a size in those units.
"""
font_size(fd::PangoFontDescription) = G_.get_size(fd)
font_size(fd::PangoFontDescription, n::Integer) = G_.set_size(fd, n)

PangoLayout(cr::cairoContext) = G_.create_layout(cr)

"""
    size(layout::PangoLayout)

Return the logical `(width, height)` of `layout` in Pango units, which are 1/1024 of a device
unit. Use `Pango.pixel_size(layout)` to get the size in device units.
"""
Base.size(layout::PangoLayout) = G_.get_size(layout)

"""
    Pango.text(layout::PangoLayout)
    Pango.text(layout::PangoLayout, str::AbstractString)

Get or set the text of `layout`. The text is plain: markup in `str` is not interpreted.
Attributes already set on `layout` are kept.
"""
text(layout::PangoLayout, str::AbstractString) = G_.set_text(layout, str, -1)

"""
    Pango.markup(layout::PangoLayout, str::AbstractString)

Set the text and attributes of `layout` from `str`, which is in
[Pango markup](https://docs.gtk.org/Pango/pango_markup.html) format. This replaces any
attributes already set on `layout`.

Throws a `GErrorException` describing the problem if `str` is not valid markup, in which case
`layout` is not changed. The characters `&` and `<` must be escaped (as `&amp;` and `&lt;`)
to appear in the text.
"""
function markup(layout::PangoLayout, str::AbstractString)
    # pango_layout_set_markup only logs a warning if the markup is invalid, so check it first
    err = GObjects.err_buf()
    ccall(("pango_parse_markup", libpango), Cint,
          (Cstring, Cint, UInt32, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Ptr{GObjects.GError}}),
          str, -1, 0, C_NULL, C_NULL, C_NULL, err)
    GObjects.check_err(err)
    G_.set_markup(layout, str, -1)
end

"""
    Pango.show_layout(cr::cairoContext, layout::PangoLayout)

Draw `layout` on `cr`, with the top-left corner of the layout at the current point and
using the current source. The current point is not changed.

If the transformation or target surface of `cr` was changed after `layout` was created from
it, call `Pango.G_.update_layout(cr, layout)` before drawing.
"""
show_layout(cr::cairoContext, layout::PangoLayout) = G_.show_layout(cr, layout)

const LayoutLineInfo = @NamedTuple{line::PangoLayoutLine, baseline::Int32, ink::_PangoRectangle, logical::_PangoRectangle}
const LayoutRunInfo = @NamedTuple{run::PangoGlyphItem, baseline::Int32, ink::_PangoRectangle, logical::_PangoRectangle}

"""
    Pango.lines(layout::PangoLayout)

Return a `Vector` with one named tuple `(; line, baseline, ink, logical)` for each line of
`layout`, from top to bottom:

- `line`: the `PangoLayoutLine`
- `baseline`: the vertical position of the baseline
- `ink`, `logical`: the ink and logical extents, with fields `x`, `y`, `width` and `height`

Positions are relative to the top-left corner of the layout and are in Pango units, which are
1/1024 of a device unit. A layout with no text has one empty line.

The result describes `layout` at the time of the call. It remains safe to use if `layout` is
later changed or freed, but Pango functions that measure or draw a line do not work on a
`line` that is no longer part of a layout.

See also [`Pango.runs`](@ref).
"""
function lines(layout::PangoLayout)
    result = LayoutLineInfo[]
    iter = G_.get_iter(layout)
    while true
        # the iterator's line belongs to the layout, so take a reference
        line = GObjects.owned_value(G_.get_line_readonly(iter)::PangoLayoutLine)
        ink, logical = G_.get_line_extents(iter)
        push!(result, (; line, baseline = G_.get_baseline(iter), ink, logical))
        G_.next_line(iter) || return result
    end
end

"""
    Pango.runs(layout::PangoLayout)

Return a `Vector` with one named tuple `(; run, baseline, ink, logical)` for each run of
`layout`, in visual order. A run is a piece of a line with a single font, direction and set of
attributes. Empty lines have no runs.

`run` is a `PangoGlyphItem`, which holds the font and the positioned glyphs. It is a copy, so
it remains valid if `layout` is later changed or freed. The other fields are as in
[`Pango.lines`](@ref).
"""
function runs(layout::PangoLayout)
    result = LayoutRunInfo[]
    iter = G_.get_iter(layout)
    while true
        run = G_.get_run_readonly(iter)
        # the iterator stops at the end of each line, where there is no run
        if run !== nothing
            ink, logical = G_.get_run_extents(iter)
            push!(result, (; run = GObjects.owned_value(run), baseline = G_.get_run_baseline(iter), ink, logical))
        end
        G_.next_run(iter) || return result
    end
end

PangoContext(fm::PangoFontMap) = G_.create_context(fm)
getindex(pc::PangoContext, fd::PangoFontDescription) = G_.load_font(pc, fd)

function _precompile_()
    ccall(:jl_generating_output, Cint, ()) == 1 || return nothing
    precompile(Tuple{typeof(__init__)})
end
_precompile_()

end
