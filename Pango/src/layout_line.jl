# Excluded from the generated code because it contains bitfields: see `bitfields.jl`.

struct _PangoLayoutLine
    layout::Ptr{GObject}
    start_index::Int32
    length::Int32
    runs::Ptr{GLib._GSList{_PangoGlyphItem}}
    bits::UInt32 # is_paragraph_start: 1 bit, resolved_dir: 3 bits
end

function Base.getproperty(line::_PangoLayoutLine, name::Symbol)
    if name === :is_paragraph_start
        isodd(getfield(line, :bits))
    elseif name === :resolved_dir
        Direction((getfield(line, :bits) >> 1) & 0x7)
    else
        getfield(line, name)
    end
end

function Base.propertynames(::_PangoLayoutLine, private::Bool=false)
    names = (:layout, :start_index, :length, :runs, :is_paragraph_start, :resolved_dir)
    private ? (names..., :bits) : names
end

mutable struct PangoLayoutLine <: GBoxed
    handle::Ptr{_PangoLayoutLine}
    function PangoLayoutLine(ref::Ptr{T}, own::Bool = false) where T <: Union{GBoxed, _PangoLayoutLine}
        x = new(ref)
        own && finalizer(GLib.delboxed, x)
        x
    end
end
register_g_type!(PangoLayoutLine, () -> ccall(("pango_layout_line_get_type", libpango), GType, ()))
push!(gboxed_types, PangoLayoutLine)

unsafe_convert(::Type{Ptr{_PangoLayoutLine}}, box::PangoLayoutLine) = convert(Ptr{_PangoLayoutLine}, box.handle)
convert(::Type{PangoLayoutLine}, p::Ptr{_PangoLayoutLine}, owns = false) = PangoLayoutLine(p, owns)
const PangoLayoutLineLike = Union{Ref{_PangoLayoutLine}, PangoLayoutLine}
convert(::Type{PangoLayoutLineLike}, p, owns) = convert(PangoLayoutLine, p, owns)

export PangoLayoutLine, PangoLayoutLineLike, _PangoLayoutLine
