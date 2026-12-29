# Misc. libgio functions

GFile(p::AbstractString) = GFile(G_.new_for_path(p))
Base.ispath(f::GFile) = G_.query_exists(f,nothing)
Base.isdir(f::GFile) = (G_.query_file_type(f,FileQueryInfoFlags_NONE,nothing)==FileType_DIRECTORY)
Base.isfile(f::GFile) = (G_.query_file_type(f,FileQueryInfoFlags_NONE,nothing)==FileType_REGULAR)
Base.islink(f::GFile) = (G_.query_file_type(f,FileQueryInfoFlags_NONE,nothing)==FileType_SYMBOLIC_LINK)
Base.basename(f::GFile) = G_.get_basename(f)
path(f::GFile) = G_.get_path(f)

query_info(f::GFile, attributes="*", flags=FileQueryInfoFlags_NONE) = G_.query_info(f,attributes,flags,nothing)
Base.keys(fi::GFileInfo) = G_.list_attributes(fi,nothing)
function getindex(fi::GFileInfo,att::AbstractString)
    typ = G_.get_attribute_type(fi,att)
    if typ == FileAttributeType_STRING
        return G_.get_attribute_string(fi,att)
    elseif typ == FileAttributeType_BYTE_STRING
        return G_.get_attribute_byte_string(fi,att)
    elseif typ == FileAttributeType_BOOLEAN
        return G_.get_attribute_boolean(fi,att)
    elseif typ == FileAttributeType_UINT32
        return G_.get_attribute_uint32(fi,att)
    elseif typ == FileAttributeType_INT32
        return G_.get_attribute_int32(fi,att)
    elseif typ == FileAttributeType_UINT64
        return G_.get_attribute_uint64(fi,att)
    elseif typ == FileAttributeType_INT64
        return G_.get_attribute_int64(fi,att)
    elseif typ == FileAttributeType_OBJECT
        return G_.get_attribute_object(fi,att)
    else
        error("unsupported FileAttributeType: $typ")
    end
end

cancel(c::GCancellable) = G_.cancel(c)
iscancelled(c::GCancellable) = G_.is_cancelled(c)

"""
    cancel_after_delay(timeout)->GCancellable

Creates and returns a `GCancellable` and after `timeout` seconds, cancels it.
"""
function cancel_after_delay(timeout)
    cancellable = GCancellable()
    if timeout > 0
        Timer(timeout) do timer
            cancel(cancellable)
        end
    end
    cancellable
end

mutable struct _GActionInterface
    g_iface::_GTypeInterface
    get_name::Ptr{Cvoid}
    get_parameter_type::Ptr{Cvoid}
    get_state_type::Ptr{Cvoid}
    get_state_hint::Ptr{Cvoid}
    get_enabled::Ptr{Cvoid}
    get_state::Ptr{Cvoid}
    change_state::Ptr{Cvoid}
    activate::Ptr{Cvoid}
end

# GSettings

GSettingsSchemaSource() = G_.settings_schema_source_get_default()

function Base.keys(s::GSettings)
    ss=s.settings_schema
    G_.list_keys(ss)
end

function Base.haskey(s::GSettings, key::AbstractString)
    ss=s.settings_schema
    G_.has_key(ss, key)
end

# GVariant type string => (Julia type, getter, setter)
const settings_accessors = Dict(
    "b" => (Bool, G_.get_boolean, G_.set_boolean),
    "i" => (Int32, G_.get_int, G_.set_int),
    "u" => (UInt32, G_.get_uint, G_.set_uint),
    "x" => (Int64, G_.get_int64, G_.set_int64),
    "t" => (UInt64, G_.get_uint64, G_.set_uint64),
    "d" => (Float64, G_.get_double, G_.set_double),
    "s" => (String, G_.get_string, G_.set_string),
)

function _settings_accessors(s::GSettings, key::AbstractString)
    # GLib aborts the process when asked for a key that is not in the schema.
    haskey(s, key) || throw(KeyError(key))
    ss=s.settings_schema
    type_string = G_.dup_string(G_.get_value_type(G_.get_key(ss, key)))
    haskey(settings_accessors, type_string) ||
        error("Settings key \"$key\" has unsupported GVariant type \"$type_string\"")
    settings_accessors[type_string]
end

function getindex(gs::GSettings, key::AbstractString, ::Type{T}) where {T <: Union{Real,AbstractString}}
    _, getter, _ = _settings_accessors(gs, key)
    convert(T, getter(gs, key))
end

function setindex!(gs::GSettings, val::Union{Real,AbstractString}, key::AbstractString)
    S, _, setter = _settings_accessors(gs, key)
    if !setter(gs, key, convert(S, val))
        G_.is_writable(gs, key) || error("Settings key \"$key\" is not writable")
        throw(ArgumentError("$(repr(val)) is outside the range allowed for settings key \"$key\""))
    end
    gs
end
