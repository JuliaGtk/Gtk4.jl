# C structs that contain bitfields. GObject introspection does not describe the layout of
# bitfields, so these are excluded from the generated code (see `gen/gen_pango.jl`). Each group
# of bitfields is stored here as one integer, `bits`, and its members are properties. The first
# member is in the least significant bit.

const _glyph_vis_attr_flags = (:is_cluster_start, :is_color)

const _log_attr_flags = (:is_line_break, :is_mandatory_break, :is_char_break, :is_white,
    :is_cursor_position, :is_word_start, :is_word_end, :is_sentence_boundary,
    :is_sentence_start, :is_sentence_end, :backspace_deletes_character, :is_expandable_space,
    :is_word_boundary, :break_inserts_hyphen, :break_removes_preceding)

struct _PangoGlyphVisAttr
    bits::UInt32
end

struct _PangoLogAttr
    bits::UInt32
end

for (T, W, WLike, flags) in ((:_PangoGlyphVisAttr, :PangoGlyphVisAttr, :PangoGlyphVisAttrLike, :_glyph_vis_attr_flags),
                             (:_PangoLogAttr, :PangoLogAttr, :PangoLogAttrLike, :_log_attr_flags))
    @eval begin
        function Base.getproperty(a::$T, name::Symbol)
            i = findfirst(==(name), $flags)
            i === nothing ? getfield(a, name) : isodd(getfield(a, :bits) >> (i - 1))
        end
        Base.propertynames(::$T, private::Bool=false) = private ? ($flags..., :bits) : $flags

        mutable struct $W
            handle::Ptr{$T}
        end
        unsafe_convert(::Type{Ptr{$T}}, box::$W) = convert(Ptr{$T}, box.handle)
        convert(::Type{$W}, p::Ptr{$T}, owns = false) = $W(p)
        const $WLike = Union{Ref{$T}, $W}
        convert(::Type{$WLike}, p, owns) = convert($W, p, owns)
        export $W, $WLike, $T
    end
end
