struct GValue
    g_type::GType
    field2::UInt64
    field3::UInt64
    GValue() = new(0, 0, 0)
end
const GValueLike = Union{Ref{GValue},GValue}
# This should be a subtype of GBoxed and the above struct should be renamed to _GValue to be consistent with other boxed types
const _GValue = GValue
Base.zero(::Type{GValue}) = GValue()
function gvalue(::Type{T}) where T
    v = Ref(GValue())
    settype!(v, T)
    v
end
function gvalue(x)
    T = typeof(x)
    v = gvalue(T)
    v[T] = x
    v
end
function gvalues(xs...)
    v = zeros(GValue, length(xs))
    for (i, x) in enumerate(xs)
        T = typeof(x)
        gv = Ref(v, i)
        if x isa GObject
            # Signals that declare a particular class reject a value whose type is just `GObject`.
            ccall((:g_value_init, libgobject), Nothing, (Ptr{GValue}, GType), gv, G_OBJECT_CLASS_TYPE(x))
            gv[GObject] = x
        else
            settype!(gv, T)  # init type
            gv[T] = x # init value
        end
    end
    finalizer((v) -> for i = 1:length(v)
            ccall((:g_value_unset, libgobject), Nothing, (Ptr{GValue},), pointer(v, i))
        end, v)
    v
end

function settype!(gv::Ref{GValue}, ::Type{T}) where T <: GBoxed
    if T == GBoxed
        error("Need GType to store GBoxed in GValue")
    end
    gtype = g_type(T)
    ccall((:g_value_init, libgobject), Nothing, (Ptr{GValue}, Csize_t), gv, gtype)
    gv
end

function settype!(gv::Ref{GValue}, ::Type{T}) where T <: CEnum.Cenum
    gtype = g_type(T)
    ccall((:g_value_init, libgobject), Nothing, (Ptr{GValue}, Csize_t), gv, gtype)
    gv
end

function setindex!(v::Base.Ref{GValue}, x, ::Type{T}) where T <: CEnum.Cenum
    ccall((:g_value_set_enum, libgobject), Nothing, (Ptr{GValue}, Cint), v, Integer(x) % Cint)
end

# `reinterpret` because the base type of an enum can be either `Int32` or `UInt32`.
function getindex(v::Base.Ref{GValue}, ::Type{T}) where T <: CEnum.Cenum
    reinterpret(T, ccall((:g_value_get_enum, libgobject), Cint, (Ptr{GValue},), v))
end

function settype!(gv::Ref{GValue}, ::Type{T}) where T <: BitFlag
    gtype = g_type(T)
    ccall((:g_value_init, libgobject), Nothing, (Ptr{GValue}, Csize_t), gv, gtype)
    gv
end

function setindex!(v::Base.Ref{GValue}, x, ::Type{T}) where T <: BitFlag
    ccall((:g_value_set_flags, libgobject), Nothing, (Ptr{GValue}, Cuint), v, Cuint(x))
end

# `reinterpret` because, unlike the constructor, it accepts bits that have no name in Julia.
function getindex(v::Base.Ref{GValue}, ::Type{T}) where T <: BitFlag
    reinterpret(T, ccall((:g_value_get_flags, libgobject), Cuint, (Ptr{GValue},), v))
end

function setindex!(dest::Base.RefValue{GValue}, src::Ref{GValue})
    ccall((:g_value_transform, libgobject), Cint, (Ptr{GValue}, Ptr{GValue}), src, dest) != 0
    src
end

function setindex!(dest::Ptr{GValue}, src::Ref{GValue})
    ccall((:g_value_transform, libgobject), Cint, (Ptr{GValue}, Ptr{GValue}), src, dest) != 0
    src
end

getindex(gv::Ref{GValue}, i::Int, ::Type{T}) where {T} = getindex(Ref(gv, i), T)
getindex(gv::Ref{GValue}, i::Int) = getindex(Ref(gv, i))
getindex(v::Ref{GValue}, i::Int, ::Type{Nothing}) = nothing

let handled = Set()
global make_gvalue, getindex
function make_gvalue(pass_x, as_ctype, to_gtype, with_id, cm::Module)
    with_id === :error && return
    if isa(with_id, Tuple)
        with_id = with_id::Tuple{Symbol, Any}
        with_id = :(ccall($(Expr(:tuple, Meta.quot(Symbol(string(with_id[1], "_get_type"))), with_id[2])), GType, ()))
        # with_id is now a GType
    end
    if pass_x !== Union{} && !(pass_x in handled)
        Core.eval(cm, quote
            function settype!(v::Base.Ref{GValue}, ::Type{T}) where T <: $pass_x
                ccall((:g_value_init, GLib.libgobject), Nothing, (Ptr{GLib.GValue}, Csize_t), v, $with_id)
                v
            end
            function Base.setindex!(v::Base.Ref{GValue}, x, ::Type{T}) where T <: $pass_x
                $(  if to_gtype == :string
                        :(x = GLib.bytestring(x))
                    elseif to_gtype == :pointer || to_gtype == :boxed
                        :(x = Ref{$pass_x}(x))
                    elseif to_gtype == :gtype
                        :(x = GLib.g_type(x))
                    end)
                ccall(($(string("g_value_set_", to_gtype)), GLib.libgobject), Nothing, (Ptr{GLib.GValue}, $as_ctype), v, x)
                if isa(v, Base.RefValue)
                    finalizer((v::Base.RefValue) -> ccall((:g_value_unset, GLib.libgobject), Nothing, (Ptr{GLib.GValue},), v), v)
                end
                v
            end
        end)
    end
    if pass_x !== Union{} && !(pass_x in handled)
        push!(handled, pass_x)
        Core.eval(cm, quote
            function Base.getindex(v::Ref{GLib.GValue}, ::Type{T}) where T <: $pass_x
                x = ccall(($(string("g_value_get_", to_gtype)), GLib.libgobject), $as_ctype, (Ptr{GLib.GValue},), v)
                if x == C_NULL
                    return nothing
                end
                $(  if to_gtype == :string
                        :(x = GLib.bytestring(x))
                    elseif pass_x == Symbol
                        :(x = Symbol(x))
                    end)
                return Base.convert(T, x)
            end
        end)
    end
    return nothing
end
end #let

macro make_gvalue(pass_x, as_ctype, to_gtype, with_id, opt...)
    esc(:(make_gvalue($pass_x, $as_ctype, $to_gtype, $with_id, $__module__, $(opt...))))
end

function make_gvalue_from_fundamental_type(i,cm)
  (name, ctype, juliatype, g_value_fn, g_variant_fn) = fundamental_types[i]
  fundamental_ids[i] === :error && return
  if juliatype !== Union{} && g_value_fn != :error
      if juliatype !==GBoxed
          Core.eval(cm, quote
            function settype!(v::Base.Ref{GValue}, ::Type{T}) where T <: $juliatype
                ccall((:g_value_init, GLib.libgobject), Nothing, (Ptr{GLib.GValue}, Csize_t), v, $(fundamental_ids[i]))
                v
            end
        end)
      end
      Core.eval(cm, quote
          function Base.setindex!(v::Base.Ref{GValue}, x, ::Type{T}) where T <: $juliatype
              $(  if g_value_fn == :string
                      :(x = GLib.bytestring(x))
                  elseif g_value_fn == :pointer
                      :(x = Ref{$juliatype}(x))
                  elseif g_value_fn == :gtype
                      :(x = GLib.g_type(x))
                  end)
              ccall(($(string("g_value_set_", g_value_fn)), GLib.libgobject), Nothing, (Ptr{GLib.GValue}, $ctype), v, x)
              if isa(v, Base.RefValue)
                  finalizer((v::Base.RefValue) -> ccall((:g_value_unset, GLib.libgobject), Nothing, (Ptr{GLib.GValue},), v), v)
              end
              v
          end
      end)
  end
  if g_value_fn == :static_string
      g_value_fn = :string
  end
  if juliatype !== Union{} && g_value_fn !== :error
      Core.eval(cm, quote
          function Base.getindex(v::Ref{GValue}, ::Type{T}) where T <: $juliatype
              x = ccall(($(string("g_value_get_", g_value_fn)), GLib.libgobject), $ctype, (Ptr{GValue},), v)
              if x == C_NULL
                  return nothing
              end
              $(  if g_value_fn == :string
                      :(x = GLib.bytestring(x))
                  elseif juliatype == Symbol
                      :(x = Symbol(x))
                  end)
              return Base.convert(T, x)
          end
      end)
  end
  fn = Core.eval(cm, quote
    function(v::Base.Ref{GValue})
              x = ccall(($(string("g_value_get_", g_value_fn)), GLib.libgobject), $ctype, (Ptr{GValue},), v)
              $(if g_value_fn == :string; :(x = (x == C_NULL ? nothing : GLib.bytestring(x))) end)
              $(if juliatype == AbstractString
                  :(return x)
              elseif juliatype !== Union{}
                  :(return x == C_NULL ? nothing : Base.convert($juliatype, x))
              else
                  :(return x)
              end)
          end
      end)
  return fn
end

const gvalue_types = Any[]
const gboxed_types = Any[]

# Index of `gboxed_types` by name, used to find the wrapper for a boxed GType. Relies on each
# boxed wrapper type having the same name as its GType.
const gboxed_names = Dict{Symbol,Any}()
const gboxed_names_count = Ref(0)

function gboxed_type_from_name(name::Symbol)
    n = length(gboxed_types)
    for i in gboxed_names_count[]+1:n
        t = gboxed_types[i]
        gboxed_names[nameof(t)] = t
    end
    gboxed_names_count[] = n
    get(gboxed_names, name, nothing)
end
const fundamental_fns = tuple(Function[ make_gvalue_from_fundamental_type(i, @__MODULE__) for
                              i in 1:length(fundamental_types)]...)
@make_gvalue(Symbol, Ptr{UInt8}, :static_string, :(g_type(AbstractString)))
#@make_gvalue(Type, GType, :gtype, (:g_gtype, :libgobject))

g_type(::Type{GValue}) = ccall(("g_value_get_type", libgobject), GType, ())
push!(gboxed_types, GValue)
function getindex(v::Base.RefValue{GValue}, ::Type{GValue})
    x = ccall(("g_value_get_boxed", libgobject), Ptr{GValue}, (Ptr{GValue},), v)
    if x == C_NULL
        return nothing
    end
    x
end

function getindex(gv::Base.Ref{GValue}, ::Type{Any})
    gtyp = gv[].g_type
    if gtyp == 0
        error("Invalid GValue type")
    end
    if gtyp == g_type(Nothing)
        return nothing
    end
    if gtyp == g_type(GBoxed)
        error("GType of $gv is GBoxed, but we need the actual type.")
    end
    # first pass: fast loop for fundamental types
    for (i, id) in enumerate(fundamental_ids)
        if id == gtyp  # if g_type == id
            return fundamental_fns[i](gv)
        end
    end
    # second pass: GBoxed types
    typ = gboxed_type_from_name(g_type_name(gtyp))
    typ === nothing || return getindex(gv, typ)
    # third pass: user defined (sub)types
    for (typ, typefn, getfn) in gvalue_types
        if g_isa(gtyp, typefn())
            return getfn(gv)
        end
    end
    if g_isa(gtyp, g_type_from_name(:GEnum)) || g_isa(gtyp, g_type_from_name(:GFlags))
        typ = _enum_type(gtyp)
        typ === nothing || return getindex(gv, typ)
    end
    # A value whose type is an interface holds a GObject.
    g_isa(gtyp, g_type_from_name(:GInterface)) && return getindex(gv, GObject)
    # last pass: check for derived fundamental types (which have not been overridden by the user)
    for (i, id) in enumerate(fundamental_ids)
        if g_isa(gtyp, id)
            return fundamental_fns[i](gv)
        end
    end
    typename = g_type_name(gtyp)
    error("Could not convert GValue of type $typename to Julia type")
end
#end

# Wrappers for boxed types and variants extracted from a `GValue` borrow its contents. Return a
# value that remains valid after the `GValue` is unset. This is not done when extracting boxed signal
# arguments because handlers may need to modify a boxed argument, such as a text iterator, in place.
owned_value(x) = x
owned_value(x::GBoxed) = typeof(x)(oftype(x.handle, glib_ref(x)), true)
function owned_value(x::GVariant)
    ref = GVariant(ccall((:g_variant_ref, libglib), Ptr{GVariant}, (Ptr{GVariant},), x))
    finalizer(ref) do v
        ccall((:g_variant_unref, libglib), Nothing, (Ptr{GVariant},), v.handle)
    end
end

### GList support for GVariant: an extracted element holds its own reference
ref_to(::Type{GVariant}, x) = ccall((:g_variant_ref_sink, libglib), Ptr{GVariant}, (Ptr{GVariant},), x)
deref_to(::Type{GVariant}, x::Ptr) = owned_value(GVariant(convert(Ptr{GVariant}, x)))
free_element(::Type{GVariant}, x::Ptr) = ccall((:g_variant_unref, libglib), Nothing, (Ptr{GVariant},), x)

is_null_wrapper(val) = (val isa GBoxed || val isa GObject || val isa GVariant) && val.handle == C_NULL

"""
    take_value!(v::Ref{GValue}, ::Type{T} = Any)

Extract the contents of `v` as a Julia value that remains valid, and unset `v`.
"""
function take_value!(v::Ref{GValue}, ::Type{T} = Any) where T
    val = v[T]
    val = is_null_wrapper(val) ? nothing : owned_value(val)
    ccall((:g_value_unset, libgobject), Nothing, (Ptr{GValue},), v)
    val
end

# Returns the `GParamSpec` of the property `name`, which can be spelled with "-" or "_".
Base.@nospecializeinfer function find_property(@nospecialize(w::GObject), name::String)
    p = ccall((:g_object_class_find_property, libgobject), Ptr{GParamSpec},
        (Ptr{Nothing}, Ptr{UInt8}), G_OBJECT_GET_CLASS(w), name)
    p == C_NULL && property_error(w, name, "does not exist")
    unsafe_load(p)
end

@noinline function property_error(@nospecialize(w::GObject), name, problem)
    throw(ArgumentError("property \"$name\" of $(g_type_name(G_OBJECT_CLASS_TYPE(w))) $problem"))
end

Base.@nospecializeinfer function check_readable(@nospecialize(w::GObject), name::String)
    param = find_property(w, name)
    ParamFlags_READABLE in ParamFlags(param.flags) || property_error(w, name, "is not readable")
    param
end

"""
    get_gobject_property(w::GObject, name::AbstractString, ::Type{T})

Get a GObject property's value as type `T`. Throws an `ArgumentError` if there is no readable
property with that name, or if its type cannot be converted to `T`.
"""
get_gobject_property(w::GObject, name::AbstractString, ::Type{T}) where T = get_gobject_property(w, String(name)::String, T)
get_gobject_property(w::GObject, name::Symbol, ::Type{T}) where T = get_gobject_property(w, String(name), T)
# `w` is only passed to `ccall`, so these methods need not be compiled for each GObject leaf type.
Base.@nospecializeinfer function get_gobject_property(@nospecialize(w::GObject), name::String, ::Type{T}) where T
    param = check_readable(w, name)
    v = gvalue(T)
    transformable = ccall((:g_value_type_transformable, libgobject), Cint,
        (GType, GType), param.value_type, v[].g_type) != 0
    transformable || property_error(w, name, "has type $(g_type_name(param.value_type)) and cannot be read as type $T")
    ccall((:g_object_get_property, libgobject), Nothing,
        (Ptr{GObject}, Ptr{UInt8}, Ptr{GValue}), w, name, v)
    take_value!(v, T)
end

"""
    get_gobject_property(w::GObject, name::AbstractString)

Get a GObject property's value. The type of the returned value depends on the property, so this function's output is type unstable.

GObject properties are mapped onto Julia instance properties, so this function is equivalent to the syntax `w.name`.

Throws an `ArgumentError` if there is no readable property with that name.

See also [`set_gobject_property!`](@ref).
"""
get_gobject_property(w::GObject, name::AbstractString) = get_gobject_property(w, String(name)::String)
get_gobject_property(w::GObject, name::Symbol) = get_gobject_property(w, String(name))
Base.@nospecializeinfer function get_gobject_property(@nospecialize(w::GObject), name::String)
    check_readable(w, name)
    v = Ref(GValue())
    ccall((:g_object_get_property, libgobject), Nothing,
        (Ptr{GObject}, Ptr{UInt8}, Ptr{GValue}), w, name, v)
    take_value!(v)
end

"""
    set_gobject_property!(w::GObject, name, ::Type{T}, value)

Set a GObject property `name` (which can be a string or symbol) to `value` converted to type `T`.
"""
set_gobject_property!(w::GObject, name, ::Type{T}, value) where T = set_gobject_property!(w, name, convert(T, value))

"""
    set_gobject_property!(w::GObject, name, value)

Set a GObject property `name` (which can be a string or symbol) to `value`. The type of `value` will be converted to match the property type, if possible.

GObject properties are mapped onto Julia instance properties, so note that this function is equivalent to the more convenient syntax `w.name = value`.

Throws an `ArgumentError` if there is no property with that name, if it cannot be set, or if `value` cannot be converted.

See also [`get_gobject_property`](@ref).
"""
set_gobject_property!(w::GObject, name::AbstractString, value) = set_gobject_property!(w::GObject, String(name)::String, value)
set_gobject_property!(w::GObject, name::Symbol, value) = set_gobject_property!(w::GObject, String(name), value)
function set_gobject_property!(@nospecialize(w::GObject), name::String, value)
    param = find_property(w, name)
    flags = ParamFlags(param.flags)
    ParamFlags_WRITABLE in flags || property_error(w, name, "is not writable")
    ParamFlags_CONSTRUCT_ONLY in flags && property_error(w, name, "can only be set when the object is constructed")
    if value!==nothing
        gv=gvalue(value)
        transformable = ccall((:g_value_type_transformable, libgobject), Cint,
            (GType, GType), gv[].g_type, param.value_type) != 0
        transformable || property_error(w, name, "has type $(g_type_name(param.value_type)) and cannot be set to a value of type $(typeof(value))")
    else
        gv = Ref(GValue())
        ccall((:g_value_init, libgobject), Nothing, (Ptr{GValue}, Csize_t), gv, param.value_type)
    end
    ccall((:g_object_set_property, libgobject), Nothing,
        (Ptr{GObject}, Ptr{UInt8}, Ptr{GValue}), w, name, gv)

    w
end

"""
    gobject_property_names(w::GObject)

Get a list of property names for the GObject `w`.
"""
function gobject_property_names(@nospecialize(w::GObject))
    n = Ref{Cuint}()
    props = ccall((:g_object_class_list_properties, libgobject), Ptr{Ptr{GParamSpec}},
        (Ptr{Nothing}, Ptr{Cuint}), G_OBJECT_GET_CLASS(w), n)
    names=Vector{Symbol}(undef,n[])
    for i = 1:n[]
        param = unsafe_load(unsafe_load(props, i))
        names[i]=Symbol(replace(bytestring(param.name),"-"=>"_"))
    end
    g_free(props)
    names
end

propertynames(w::GObject) = (gobject_property_names(w)...,fieldnames(typeof(w))...)

function getproperty(w::GObject, name::Symbol)
    in(name, fieldnames(typeof(w))) && return getfield(w, name)
    get_gobject_property(w,name)
end

function setproperty!(w::GObject, name::Symbol, val)
    in(name, fieldnames(typeof(w))) && return setfield!(w, name, val)
    set_gobject_property!(w,name,val)
end
