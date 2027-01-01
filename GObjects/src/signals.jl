"""
    signal_connect(callback, object::GObject, signal_name; after=false)
    signal_connect(callback, object::GObject, signal_name, return_type, argument_types; after=false, user_data=object)

Connects `callback` to `signal_name` on `object`, so that `callback` is invoked
whenever `object` emits that signal. Returns a handler ID (a `Culong`) that can be
passed to [`signal_handler_disconnect`](@ref), [`signal_handler_block`](@ref), or
[`signal_handler_unblock`](@ref). Throws an `ArgumentError` if `object` has no signal with
that name.

The three-argument form is the common one, typically used with `do`-block syntax:
```julia
signal_connect(action, "activate") do a, parameter
    println("activated!")
end
```
`callback` is called with `object` followed by the signal's own parameters; each
argument is converted to and from a Julia value via `GValue`. Pass `after=true` to
have `callback` run after the default handler for the signal.

Boxed arguments, such as a `GdkRectangle`, refer to memory that belongs to the emitter of the
signal. They must not be used after `callback` returns.

The five-argument form calls `callback` directly with the C argument types listed in
`argument_types` and return type `return_type`, bypassing `GValue` conversion. This
takes more care to set up but performs better, and it supports signals and argument
types that the conversion machinery does not. `callback` is called with a pointer to
`object`, the signal's own parameters, and `user_data`. If `user_data` is an interface
wrapper, such as `GAction(object)`, `callback` gets the object it wraps instead. The handler
keeps `callback` and `user_data` alive while it is connected, except that a `user_data` which
is `object` itself does not keep `object` alive.

In both forms `after` can also be given as the next positional argument, followed in
the five-argument form by `user_data`.

See also [`signal_emit`](@ref).
"""
function signal_connect(@nospecialize(cb::Function), w::GObject, sig::AbstractStringLike,
        ::Type{RT}, param_types::Tuple, after::Bool, user_data) where RT
    # could use signal_query to check RT and param_types and throw an error if not correct
    signal_connect_generic(cb, w, sig, RT, param_types, after, user_data)
end
signal_connect(@nospecialize(cb::Function), w::GObject, sig::AbstractStringLike,
        ::Type{RT}, param_types::Tuple, after::Bool; user_data = w) where RT =
    signal_connect(cb, w, sig, RT, param_types, after, user_data)
signal_connect(@nospecialize(cb::Function), w::GObject, sig::AbstractStringLike,
        ::Type{RT}, param_types::Tuple; after::Bool = false, user_data = w) where RT =
    signal_connect(cb, w, sig, RT, param_types, after, user_data)

# Throws an error unless `w` has the signal `sig`, which can include a detail, as in
# "notify::title". Returns the name to use when connecting to it. GLib accepts "_" in place of
# "-" in the names of signals and properties, but not in the detail of a "notify" signal: a
# handler connected to "notify::margin_top" would never be called.
Base.@nospecializeinfer function check_signal_name(@nospecialize(w::GObject), sig::String)
    gtype = G_OBJECT_CLASS_TYPE(w)
    valid = ccall((:g_signal_parse_name, libgobject), Cint,
        (Ptr{UInt8}, GType, Ptr{Cuint}, Ptr{UInt32}, Cint), sig, gtype, Ref{Cuint}(), Ref{UInt32}(), false) != 0
    valid || throw(ArgumentError("$(g_type_name(gtype)) has no signal \"$sig\""))
    prefix = "notify::"
    startswith(sig, prefix) || return sig
    param = find_property(w, String(chopprefix(sig, prefix)))
    prefix * bytestring(param.name)
end

# GLib returns 0 when connecting fails, for example because the signal does not support details.
function check_handler_id(id::Culong, sig)
    id == 0 && throw(ArgumentError("could not connect to signal \"$sig\""))
    id
end

# The callback and user data of one connected handler, passed to GLib as its user data. It is
# preserved while the handler is connected, and so is everything it refers to.
mutable struct SignalData{F, T}
    callback::F
    user_data::T
end

# User data that is the emitting object itself. It is stored as a pointer to the wrapper, since
# a reference would keep the object, and therefore the handler, alive forever.
struct EmitterData{T <: GObject}
    wrapper::Ptr{Nothing}
end

signal_user_data(user_data) = user_data
signal_user_data(user_data::EmitterData{T}) where T = unsafe_pointer_to_objref(user_data.wrapper)::T

# `args` are the C callback's arguments, the last of which is the SignalData.
function signal_trampoline(args::Vararg{Any, N}) where N
    data = args[N]::SignalData
    data.callback(Base.front(args)..., signal_user_data(data.user_data))
end

# The function pointer is for a global function because closure cfunctions, made with
# `@cfunction(\$f, ...)`, are not supported on all platforms.
@generated function signal_cfunction(::Type{D}, ::Type{rt}, ::Type{at}) where {D, rt, at<:Tuple}
    :(@cfunction(signal_trampoline, $rt, ($(at.parameters...), Ref{$D})))
end

function signal_connect_generic(@nospecialize(cb::Function), w::GObject, sig::AbstractStringLike,
        ::Type{RT}, param_types::Tuple, after::Bool = false, user_data::CT = w) where {CT, RT}
    # Unlike the object it wraps, an interface wrapper is immutable, so GLib can't refer to it.
    if user_data isa GInterface
        return signal_connect_generic(cb, w, sig, RT, param_types, after, wrapped_object(user_data))
    end
    name = check_signal_name(w, String(sig))
    data = if user_data === w
        emitter = gobject_ref(w)
        SignalData(cb, EmitterData{typeof(emitter)}(pointer_from_objref(emitter)))
    else
        SignalData(cb, user_data)
    end
    callback = signal_cfunction(typeof(data), RT, Tuple{Ptr{GObject}, param_types...})
    ref, deref = gc_ref_closure(data)
    id = ccall((:g_signal_connect_data, libgobject), Culong,
                 (Ptr{GObject}, Ptr{UInt8}, Ptr{Nothing}, Ptr{Nothing}, Ptr{Nothing}, GEnum),
                 w,
                 name,
                 callback,
                 ref,
                 deref,
                 after ? ConnectFlags_AFTER : 0)
    return check_handler_id(id, sig)
end

function signal_connect(@nospecialize(cb::Function), @nospecialize(w::GObject), sig::AbstractStringLike, after::Bool)
    _signal_connect(cb, w, sig, after, false, nothing, nothing)
end
signal_connect(@nospecialize(cb::Function), @nospecialize(w::GObject), sig::AbstractStringLike; after::Bool = false) =
    signal_connect(cb, w, sig, after)

struct GClosure
    handle::Ptr{Nothing}
end

function _setup_closure(closuref, cb)
    closure_env = convert(Ptr{Ptr{Nothing}}, closuref + sizeof_gclosure)
    unsafe_store!(convert(Ptr{Int}, closure_env), 0, 2)
    ref_cb, deref_cb = invoke(gc_ref_closure, Tuple{Function}, cb)
    unsafe_store!(closure_env, ref_cb, 1)
    ccall((:g_closure_add_invalidate_notifier, libgobject), Nothing,
        (Ptr{Nothing}, Ptr{Nothing}, Ptr{Nothing}), closuref, ref_cb, deref_cb)
    ccall((:g_closure_set_marshal, libgobject), Nothing,
        (Ptr{Nothing}, Ptr{Nothing}), closuref, JuliaClosureMarshal::Ptr{Nothing})
end

function create_closure(@nospecialize(cb::Function))
    closuref = ccall((:g_closure_new_simple, libgobject), Ptr{Nothing}, (Cuint, Ptr{Nothing}), sizeof_gclosure::Int + Sys.WORD_SIZE * 2, C_NULL)
    _setup_closure(closuref, cb)
    GClosure(closuref)
end

function create_closure(@nospecialize(cb::Function), @nospecialize(w::GObject))
    closuref = ccall((:g_closure_new_object, libgobject), Ptr{Nothing}, (Cuint, Ptr{GObject}), sizeof_gclosure::Int + Sys.WORD_SIZE * 2, w)
    _setup_closure(closuref, cb)
    GClosure(closuref)
end

function _signal_connect(@nospecialize(cb::Function), @nospecialize(w::GObject), sig::AbstractStringLike, after::Bool, gtk_call_conv::Bool, param_types, user_data)
    @assert sizeof_gclosure > 0
    name = check_signal_name(w, String(sig))
    closure = create_closure(cb, w)
    id = ccall((:g_signal_connect_closure, libgobject), Culong,
        (Ptr{GObject}, Ptr{UInt8}, Ptr{Nothing}, Cint), w, name, closure.handle, after)
    return check_handler_id(id, sig)
end
function GClosureMarshal(closuref::Ptr{Nothing}, return_value::Ptr{GValue}, n_param_values::Cuint,
                         param_values::Ptr{GValue}, invocation_hint::Ptr{Nothing}, marshal_data::Ptr{Nothing})
    @assert sizeof_gclosure > 0
    closure_env = convert(Ptr{Any}, closuref + sizeof_gclosure)
    cb = unsafe_load(closure_env, 1)::Function
    gtk_calling_convention = (0 != unsafe_load(convert(Ptr{Int}, closure_env),  2))
    @assert gtk_calling_convention == false
    params = Vector{Any}(undef, n_param_values)
    g_siginterruptible(GClosureInvocation(cb, return_value, n_param_values, param_values, params), cb)
    return nothing
end

# A callable struct rather than a closure: a closure's type is parameterized by the
# concrete type of `cb`, which would force `g_siginterruptible` and the body below to be
# compiled again for every distinct callback.
struct GClosureInvocation
    cb::Function
    return_value::Ptr{GValue}
    n_param_values::Cuint
    param_values::Ptr{GValue}
    params::Vector{Any}
end

function (inv::GClosureInvocation)()
    (; cb, return_value, n_param_values, param_values, params) = inv
    for i = 1:n_param_values
        r=Ref(unsafe_load(param_values, i))
        param = r[Any]
        # Variants are immutable, so a handler can be given one that it can keep.
        params[i] = param isa GVariant && !is_null_wrapper(param) ? owned_value(param) : param
    end
    # note: make sure not to leak any of the GValue objects into this task switch, since many of them were alloca'd
    retval = cb(params...) # object, args...
    if return_value != C_NULL && retval !== nothing
        gtyp = unsafe_load(return_value).g_type
        if gtyp != g_type(Nothing) && gtyp != 0
            try
                return_value[] = gvalue(retval)
            catch
                @async begin # make this async to prevent task switches from being present right here
                    blame(cb)
                    println("ERROR: failed to set return value of type $(typeof(retval)); did your callback return an unintentional value?")
                end
            end
        end
    end
    return nothing
end

# Shortcut for creating callbacks that don't corrupt the state of C libraries if
# there's an error
macro guarded(ex...)
    retval = nothing
    if length(ex) == 2
        retval = ex[1]
        ex = ex[2]
    else
        length(ex) == 1 || error("@guarded requires 1 or 2 arguments")
        ex = ex[1]
    end
    # do-block syntax
    if ex.head == :do && length(ex.args) >= 2 && ex.args[2].head == :->
        newbody = _guarded(ex.args[2], retval)
        ret = deepcopy(ex)
        ret.args[2] = Expr(ret.args[2].head, ret.args[2].args[1], newbody)
        return esc(ret)
    end
    newbody = _guarded(ex, retval)
    esc(Expr(ex.head, ex.args[1], newbody))
end

function _guarded(ex, retval)
    isa(ex, Expr) && (
        ex.head == :-> ||
        (ex.head == :(=) && isa(ex.args[1], Expr) && ex.args[1].head == :call) ||
        ex.head == :function
    ) || error("@guarded requires an expression defining a function")
    quote
        begin
            try
                $(ex.args[2])
            catch err
                @warn("Error in @guarded callback", exception=(err, catch_backtrace()))
                $retval
            end
        end
    end
end

function blame(@nospecialize(cb))
    @warn "Executing $cb:"
end

"""
    signal_handler_disconnect(w::GObject, id)

Disconnect a signal handler from the object `w` by its `id`.
"""
signal_handler_disconnect(@nospecialize(w::GObject), handler_id::Culong) =
    ccall((:g_signal_handler_disconnect, libgobject), Nothing, (Ptr{GObject}, Culong), w, handler_id)

"""
    signal_handler_block(w::GObject, id)

Temporarily block a signal handler from running on a `GObject` instance.

See also [`signal_handler_unblock`](@ref).
"""
signal_handler_block(@nospecialize(w::GObject), handler_id::Culong) =
    ccall((:g_signal_handler_block, libgobject), Nothing, (Ptr{GObject}, Culong), w, handler_id)

"""
    signal_handler_unblock(w::GObject, id)

Unblock a signal handler that had been previously blocked.

See also [`signal_handler_block`](@ref).
"""
signal_handler_unblock(@nospecialize(w::GObject), handler_id::Culong) =
    ccall((:g_signal_handler_unblock, libgobject), Nothing, (Ptr{GObject}, Culong), w, handler_id)

"""
    signal_handler_is_connected(w::GObject, id) -> Bool

Return `true`/`false` depending on whether `w` has a connected signal handler with
the given `id`.
"""
signal_handler_is_connected(@nospecialize(w::GObject), handler_id::Culong) =
    ccall((:g_signal_handler_is_connected, libgobject), Cint, (Ptr{GObject}, Culong), w, handler_id) == 1

"""
    signal_emit(w::GObject, sig::AbstractStringLike, ::Type{RT}, args...) where RT

Cause an object signal to be emitted. The return type `RT` and the correct number of arguments (of the correct type) must be provided. The argument list should exclude the `user_data` argument.
"""
function signal_emit(w::GObject, sig::AbstractStringLike, ::Type{RT}, args...) where RT
    i = isa(sig, AbstractString) ? something(findfirst("::", sig), 0:-1) : (0:-1)
    if !isempty(i)
        detail = quark_from_string(sig[last(i) + 1:end])
        sig = sig[1:first(i)-1]
    else
        detail = UInt32(0)
    end
    signal_id = ccall((:g_signal_lookup, libgobject), Cuint, (Ptr{UInt8}, Csize_t), sig, G_OBJECT_CLASS_TYPE(w))
    signal_id == 0 && throw(ArgumentError("$(g_type_name(G_OBJECT_CLASS_TYPE(w))) has no signal \"$sig\""))
    return_value = RT === Nothing ? C_NULL : gvalue(RT)
    gvals = gvalues(w, args...)
    GC.@preserve gvals return_value ccall((:g_signal_emitv, libgobject), Nothing, (Ptr{GValue}, Cuint, UInt32, Ptr{GValue}), gvals, signal_id, detail, return_value)
    RT === Nothing ? nothing : take_value!(return_value, RT)
end

g_stack = nothing # need to call g_loop_run from only one stack
const g_yielded = Ref(false) # when true, use the `g_doatomic` queue to run sigatom functions
const g_doatomic = [] # (work, notification) scheduler queue
const g_sigatom_flag = Ref(false) # keep track of Base sigatomic state
function g_sigatom(@nospecialize(f)) # calls f, where f never throws (but this function may throw)
    global g_sigatom_flag, g_stack, g_doatomic
    prev = g_sigatom_flag[]
    stk = g_stack
    ct = current_task()
    if g_yielded[]
        @assert g_stack !== nothing
        b = (g_stack != ct)::Bool
        @assert b
        @assert !prev
        push!(g_doatomic, (f, ct))
        return wait()
    end

    if !prev
        Base.sigatomic_begin()
        g_sigatom_flag[] = true
    end
    ret = nothing
    try
        if g_stack === ct
            ret = f()
        else
            @assert g_stack === nothing && !prev
            g_stack = ct
            ret = f()
        end
    catch err
        g_stack = stk
        @assert g_sigatom_flag[]
        if !prev
            g_sigatom_flag[] = false
            Base.sigatomic_end() # may throw SIGINT
        end
        Base.println("FATAL ERROR: GLib state corrupted by error thrown in a callback:")
        Base.display_error(err, catch_backtrace())
        println()
        rethrow(err)
    end
    g_stack = stk
    @assert g_sigatom_flag[]
    if !prev
        g_sigatom_flag[] = false
        Base.sigatomic_end() # may throw SIGINT
    end
    return ret
end

function g_siginterruptible(f, @nospecialize(cb)) # calls f (which may throw), but this function never throws
    global g_sigatom_flag, g_stack
    prev = g_sigatom_flag[]
    @assert xor(prev, (current_task() !== g_stack))
    try
        if prev
            # also know that current_task() === g_stack
            g_sigatom_flag[] = false
            Base.sigatomic_end() # may throw SIGINT
        end
        f()
    catch err
        bt = catch_backtrace()
        @async begin # make this async to prevent task switches from being present right here
            blame(cb)
            Base.display_error(err, bt)
            println()
        end
    end
    @assert !g_sigatom_flag[]
    if prev
        Base.sigatomic_begin()
        g_sigatom_flag[] = true
    end
    nothing
end

function g_yield(data)
    global g_yielded, g_doatomic
    while true
        g_yielded[] = true
        g_siginterruptible(yield, yield)
        g_yielded[] = false
        run_delayed_finalizers()

        if isempty(g_doatomic)
            return Int32(true)
        else
            f, t = pop!(g_doatomic)
            ret = nothing
            iserror = false
            try
                ret = f()
            catch err
                iserror = true
                ret = err
            end
            schedule(t, ret, error = iserror)
        end
    end
end

mutable struct _GPollFD
  @static Sys.iswindows() ? fd::Int : fd::Cint
  events::Cushort
  revents::Cushort
  _GPollFD(fd, ev) = new(fd, ev, 0)
end

uv_pollfd::_GPollFD = _GPollFD(0,0)

mutable struct _GSourceFuncs
    prepare::Ptr{Nothing}
    check::Ptr{Nothing}
    dispatch::Ptr{Nothing}
    finalize::Ptr{Nothing}
    closure_callback::Ptr{Nothing}
    closure_marshal::Ptr{Nothing}
end
function new_gsource(source_funcs::_GSourceFuncs)
    sizeof_gsource = Sys.WORD_SIZE
    gsource = C_NULL
    while gsource == C_NULL
        sizeof_gsource += Sys.WORD_SIZE
        gsource = ccall((:g_source_new, libglib), Ptr{Nothing}, (Ptr{_GSourceFuncs}, Int), Ref(source_funcs), sizeof_gsource)
    end
    gsource
end

expiration::UInt64 = UInt64(0)
# `Base.Workqueue` is not the live queue on Julia ≥ 1.13 (it is a stale object created
# during sysimage build), so look up the queue of the thread running the GLib loop.
_isempty_workqueue() = isempty(Base.workqueue_for(Threads.threadid()))
uv_loop_alive(evt) = ccall(:uv_loop_alive, Cint, (Ptr{Nothing},), evt) != 0

function uv_prepare(src::Ptr{Nothing}, timeout::Ptr{Cint})
    global expiration, uv_pollfd
    local tmout_ms::Cint
    evt = Base.eventloop()
    if !_isempty_workqueue()
        tmout_ms = 0
    elseif !uv_loop_alive(evt)
        tmout_ms = -1
    elseif uv_pollfd.revents != 0
        tmout_ms = 0
    else
        ccall(:uv_update_time, Nothing, (Ptr{Nothing},), evt)
        tmout_ms = ccall(:uv_backend_timeout, Cint, (Ptr{Nothing},), evt)
        tmout_min::Cint = (uv_pollfd::_GPollFD).fd == -1 ? 10 : 5000
        if tmout_ms < 0 || tmout_ms > tmout_min
            tmout_ms = tmout_min
        end
    end
    timeout != C_NULL && unsafe_store!(timeout, tmout_ms)
    if tmout_ms < 0
        expiration = typemax(UInt64)
    elseif tmout_ms > 0
        now = ccall((:g_source_get_time, libglib), UInt64, (Ptr{Nothing},), src)
        expiration = convert(UInt64, now + tmout_ms * 1000)
    else #tmout_ms == 0
        expiration = UInt64(0)
    end
    Int32(tmout_ms == 0)
end
function uv_check(src::Ptr{Nothing})
    global expiration
    ex = expiration::UInt64
    if !_isempty_workqueue()
        return Int32(1)
    elseif !uv_loop_alive(Base.eventloop())
        return Int32(0)
    elseif ex == 0
        return Int32(1)
    elseif uv_pollfd.revents != 0
        return Int32(1)
    else
        now = ccall((:g_source_get_time, libglib), UInt64, (Ptr{Nothing},), src)
        return Int32(ex <= now)
    end
end
function uv_dispatch(src::Ptr{Nothing}, callback::Ptr{Nothing}, data)
    return ccall(callback, Cint, (UInt,), data)
end

sizeof_gclosure::Int = 0
jlref_quark::UInt32 = 0
function __init__gtype__()
    global jlref_quark = quark"julia_ref"
    global sizeof_gclosure = Sys.WORD_SIZE
    closure = C_NULL
    while closure == C_NULL
        sizeof_gclosure += Sys.WORD_SIZE
        closure = ccall((:g_closure_new_simple, libgobject), Ptr{Nothing}, (Int, Ptr{Nothing}), sizeof_gclosure, C_NULL)
    end
    ccall((:g_closure_sink, libgobject), Nothing, (Ptr{Nothing},), closure)
    gtype_wrapper_cache_init()
end

const uv_int_enabled=Ref(false)

function __init__gmainloop__()
    global uv_sourcefuncs = _GSourceFuncs(
        @cfunction(uv_prepare, Cint, (Ptr{Nothing}, Ptr{Cint})),
        @cfunction(uv_check, Cint, (Ptr{Nothing},)),
        @cfunction(uv_dispatch, Cint, (Ptr{Nothing}, Ptr{Nothing}, Int)),
        C_NULL, C_NULL, C_NULL)
    src = new_gsource(uv_sourcefuncs)
    ccall((:g_source_set_can_recurse, libglib), Nothing, (Ptr{Nothing}, Cint), src, true)
    ccall((:g_source_set_name, libglib), Nothing, (Ptr{Nothing}, Ptr{UInt8}), src, "uv loop")
    ccall((:g_source_set_callback, libglib), Nothing, (Ptr{Nothing}, Ptr{Nothing}, UInt, Ptr{Nothing}),
        src, @cfunction(g_yield, Cint, (UInt,)), 1, C_NULL)

    uv_int_setting = @load_preference("uv_loop_integration", "auto")::String
    if uv_int_setting == "enabled"
        uv_int_enabled[] = true
    elseif uv_int_setting == "disabled"
        uv_int_enabled[] = false
    else # "auto" or anything else
        # enabled by default only on Macs in an interactive session, where it prevents REPL lag
        uv_int_enabled[] = Sys.isapple() && isinteractive()
    end
    uv_fd = !uv_int_enabled[] || Sys.iswindows() ? -1 : ccall(:uv_backend_fd, Cint, (Ptr{Nothing},), Base.eventloop())
    global uv_pollfd = _GPollFD(uv_fd, 0x1)
    if (uv_pollfd::_GPollFD).fd != -1
        ccall((:g_source_add_poll, libglib), Nothing, (Ptr{Nothing}, Ptr{_GPollFD}), src, Ref(uv_pollfd::_GPollFD))
    end

    ccall((:g_source_attach, libglib), Cuint, (Ptr{Nothing}, Ptr{Nothing}), src, C_NULL)
    ccall((:g_source_unref, libglib), Nothing, (Ptr{Nothing},), src)
    nothing
end

"""
    waitforsignal(obj::GObject, signal)

Returns when a GObject's signal is emitted. When using Gtk4, this can be used to
wait for a window to be closed. This function should only be used for signals that return nothing, with one
exception: the "close-request" signal of GtkWindow.
"""
waitforsignal(obj::GObject,signal) = _waitforsignal(obj, signal, nothing)

# `result` is what the signal handler returns.
function _waitforsignal(@nospecialize(obj::GObject), signal, result)
  c = Condition()
  id = signal_connect(obj, signal) do args...
      notify(c)
      result
  end
  try
      wait(c)
  finally
      # destroying a widget disconnects its handlers
      if getfield(obj, :handle) != C_NULL && signal_handler_is_connected(obj, id)
          signal_handler_disconnect(obj, id)
      end
  end
  nothing
end

"""
    on_notify(f, object::GObject, property, user_data = object, after = false)

Connect a callback `f` to the object's "notify::property" signal that will be
called whenever the property changes. The callback signature should be
`f(::Ptr, param::Ptr{GParamSpec}, user_data)` and the function should return `nothing`.
Throws an `ArgumentError` if the object has no property with that name.
"""
function on_notify(f, object::GObject, property::AbstractString, user_data = object, after = false)
    signal_connect_generic(f, object, "notify::$property", Nothing, (Ptr{GParamSpec},), after, user_data)
end
on_notify(f, object::GObject, property::Symbol, user_data = object, after = false) = on_notify(f, object, String(property), user_data, after)

# Per-type signal metadata is filled in by GI for each subtype of GObject (including
# subtypes defined in other packages, such as Gtk4). It is stored here in plain
# dictionaries rather than as a method per type: a generic function acquires a new
# method for every GObject subtype that way, and when the subtype and the function
# live in different packages, the runtime has to weave that method into a foreign,
# already-precompiled method table on every load -- with hundreds of GTK widget
# types, that dominates load time. A dictionary lookup keeps the growth in generated
# code as data, not as method-table churn.
const _signal_names = Dict{Type,Vector{Symbol}}(GObject => [:notify])
const _signal_types = Dict{Type,Dict{Symbol,Tuple{Any,Any}}}(
    GObject => Dict(:notify => (:Nothing, Any[:(Ptr{GParamSpec})])))

"""
    register_signals!(T::Type, names::Vector{Symbol})

Record the names of the signals introduced by `T` itself (not inherited from its
supertype). Called from generated code in this package.
"""
register_signals!(T, names::Vector{Symbol}) = (_signal_names[T::Type] = names; nothing)

"""
    register_signal_types!(T::Type, d::Dict{Symbol,Tuple{Any,Any}})

Record the callback return/argument types for the signals introduced by `T` itself.
Called from generated code in this package.
"""
register_signal_types!(T, d::Dict{Symbol,Tuple{Any,Any}}) = (_signal_types[T::Type] = d; nothing)

# See the matching comment on `_g_type_providers` in gtype.jl: a downstream
# package hands over its own, locally-populated signal-name/-type Dicts once,
# from its own `__init__`, instead of registering per type.
const _signal_name_providers = Dict{Type,Vector{Symbol}}[]
const _signal_type_providers = Dict{Type,Dict{Symbol,Tuple{Any,Any}}}[]

"""
    register_signal_provider!(names::Dict{Type,Vector{Symbol}}, types::Dict{Type,Dict{Symbol,Tuple{Any,Any}}})

Add another package's own signal-name/-type registries to consult when this
package's own registries have no entry for a type or any of its ancestors.
Called once per providing package, from that package's `__init__`.
"""
function register_signal_provider!(names::Dict{Type,Vector{Symbol}}, types::Dict{Type,Dict{Symbol,Tuple{Any,Any}}})
    push!(_signal_name_providers, names)
    push!(_signal_type_providers, types)
    nothing
end

function _own_signal_names_all(T)
    own = get(_signal_names, T, nothing)
    own !== nothing && return own
    for d in _signal_name_providers
        own = get(d, T, nothing)
        own !== nothing && return own
    end
    nothing
end

function _find_signal_type_entry(T, name)
    sd = get(_signal_types, T, nothing)
    if sd !== nothing
        entry = get(sd, name, nothing)
        entry !== nothing && return entry
    end
    for d in _signal_type_providers
        sd = get(d, T, nothing)
        if sd !== nothing
            entry = get(sd, name, nothing)
            entry !== nothing && return entry
        end
    end
    nothing
end

"""
    signalnames(::Type{T}) where T <: GObject

Returns a list of the names of supported signals for T.
"""
function signalnames(::Type{T}) where T<:GObject
    own = something(_own_signal_names_all(T), Symbol[])
    T === GObject ? own : vcat(own, signalnames(supertype(T)))
end

# Evaluates a type expression registered for the signals of `T`. The expression can use names
# from the module that defines `T`. It can also use names from GObjects that the module has
# not imported.
function _eval_signal_type(T, ex)
    try
        Core.eval(parentmodule(T), ex)
    catch e
        e isa UndefVarError || rethrow()
        Core.eval(GObjects, ex)
    end
end

"""
    signal_return_type(::Type{T}, name::Symbol) where T <: GObject

Gets the return type for the callback for the signal `name` of a `GObject` type
(for example `GSimpleAction`).
"""
function signal_return_type(::Type{T}, name::Symbol) where T<:GObject
    entry = _find_signal_type_entry(T, name)
    entry !== nothing && return _eval_signal_type(T, entry[1])
    T === GObject && throw(KeyError(name))
    signal_return_type(supertype(T), name)
end

"""
    signal_argument_types(::Type{T}, name::Symbol) where T <: GObject

Gets the argument types for the callback for the signal `name` of a `GObject` type
(for example `GSimpleAction`).
"""
function signal_argument_types(::Type{T}, name::Symbol) where T<:GObject
    entry = _find_signal_type_entry(T, name)
    entry !== nothing && return Tuple(_eval_signal_type(T, ex) for ex in entry[2])
    T === GObject && throw(KeyError(name))
    signal_argument_types(supertype(T), name)
end
