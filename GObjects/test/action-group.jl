using GObjects
using GObjects: GParamSpec
using Test

function can_use_closure_cfunction()
    return !(Sys.ARCH === :aarch64 || Sys.ARCH === :armv7l || Sys.ARCH === :armv6l)
end

module SignalTypesTestModule
import GObjects: GObject, register_signal_types!
struct LocalType end
abstract type TestObject <: GObject end
abstract type TestSubObject <: TestObject end
register_signal_types!(TestObject, Dict{Symbol,Tuple{Any,Any}}(
    :test => (:LocalType, Any[:(Ptr{LocalType}), :(Ptr{GParamSpec}), :Int32]),
    :empty => (:Nothing, Any[]),
    :bad => (:NoSuchType, Any[])))
end

@testset "signal basics" begin

@test signal_return_type(GObject, :notify) == Nothing
@test signal_argument_types(GObject, :notify) == (Ptr{GParamSpec},)

signames = signalnames(GSimpleAction)
@test :notify in signames
@test :activate in signames
@test :change_state in signames

@test signal_return_type(GSimpleAction, :notify) == Nothing

# types can be named as in the module that defines the object, or as in GObjects
@test signal_return_type(SignalTypesTestModule.TestObject, :test) == SignalTypesTestModule.LocalType
@test signal_argument_types(SignalTypesTestModule.TestObject, :test) ==
    (Ptr{SignalTypesTestModule.LocalType}, Ptr{GParamSpec}, Int32)
@test signal_argument_types(SignalTypesTestModule.TestObject, :empty) == ()
@test signal_argument_types(SignalTypesTestModule.TestSubObject, :test) ==
    signal_argument_types(SignalTypesTestModule.TestObject, :test)
@test_throws UndefVarError signal_return_type(SignalTypesTestModule.TestObject, :bad)
@test signal_argument_types(GSimpleAction, :notify) == (Ptr{GParamSpec},)

end

@testset "waitforsignal" begin

a=GSimpleAction("do-something",nothing)
a.enabled=false

g_timeout_add(500) do
    a.enabled=true
end
GObjects.waitforsignal(a,"notify::enabled")

# the handler is disconnected
signal_id = ccall((:g_signal_lookup, GObjects.libgobject), Cuint, (Cstring, Csize_t), "notify", GObjects.G_OBJECT_CLASS_TYPE(a))
@test ccall((:g_signal_has_handler_pending, GObjects.libgobject), Cint, (Ptr{GObject}, Cuint, UInt32, Cint),
            a, signal_id, GObjects.quark_from_string("enabled"), true) == 0

end

# GSimpleAction is an object with properties

@testset "simple action" begin

a=GObjects.G_.SimpleAction_new("do-something",nothing)
@test "do-something" == GObjects.G_.get_name(GAction(a))
@test a.name == "do-something"

@test nothing == GObjects.G_.get_parameter_type(GAction(a))
@test a.parameter_type == nothing
@test a.state == nothing
@test a.state_type == nothing
@test a.enabled == true

repr = Base.print_to_string(a) # should display properties
@test endswith(repr,')')
@test occursin("name=\"do-something\"",repr)
@test occursin("enabled=true",repr)

# test properties
gpropnames = GObjects.gobject_property_names(a)
@test :name in gpropnames
@test :enabled in gpropnames
@test !(:handle in gpropnames)

propnames = propertynames(a)
@test :name in propnames
@test :enabled in propnames
@test :handle in propnames

GObjects.propertyinfo(a,:name)
@test_throws ArgumentError GObjects.propertyinfo(a,:serial_number)

# test keyword constructor

a2 = GSimpleAction("do-something-else";enabled=false)
@test a2.enabled == false

a3 = GSimpleAction("do-something-again";enabled=true)
@test a3.enabled == true

a4 = GSimpleAction("with-parameter", Bool; enabled=false)
@test a4.enabled == false
@test GObjects.G_.get_parameter_type(a4) == GObjects.GVariantType(Bool)

a5 = GSimpleAction("with-state", Nothing, true; enabled=false)
@test a5.enabled == false
@test a5.state == GVariant(true)

end

@testset "variant signal arguments" begin

a = GSimpleAction("variant-argument", String)
received = GVariant[]
signal_connect((_, parameter) -> (push!(received, parameter); nothing), a, "activate")
for i = 1:100
    GObjects.activate(a, GVariant("parameter $i"))
end
GC.gc()
filler = [GVariant("filler $i") for i = 1:1000]
@test [v[String] for v in received] == ["parameter $i" for i = 1:100]

end

@testset "signal_connect arguments" begin

order = Symbol[]
a = GSimpleAction("ordered")
# "after" handlers run last regardless of when they were connected
signal_connect((_...) -> (push!(order, :after_keyword); nothing), a, "activate"; after=true)
signal_connect((_...) -> (push!(order, :after_positional); nothing), a, "activate", true)
signal_connect((_...) -> (push!(order, :default); nothing), a, "activate")
signal_connect((_...) -> (push!(order, :before_keyword); nothing), a, "activate"; after=false)
GObjects.activate(a)
@test order == [:default, :before_keyword, :after_keyword, :after_positional]

end

@static if can_use_closure_cfunction()
    @testset "signal_connect arguments with cfunction" begin

    function record(ptr, par, user_data)
        log, label = user_data
        push!(log, label)
        nothing
    end
    default_user_data = Ref{Any}()
    function record_default(ptr, par, user_data)
        default_user_data[] = user_data
        nothing
    end

    order = Symbol[]
    a = GSimpleAction("ordered")
    types = (Ptr{GVariant},)
    signal_connect(record, a, "activate", Nothing, types; after=true, user_data=(order, :after_keyword))
    signal_connect(record, a, "activate", Nothing, types, true; user_data=(order, :mixed))
    signal_connect(record, a, "activate", Nothing, types, true, (order, :after_positional))
    signal_connect(record, a, "activate", Nothing, types; user_data=(order, :default))
    signal_connect(record_default, a, "activate", Nothing, types)
    GObjects.activate(a)
    @test order == [:default, :after_keyword, :mixed, :after_positional]
    @test default_user_data[] === a

    end
end

@testset "simple action group" begin
a=GObjects.G_.SimpleAction_new("do-something",nothing)
g=GObjects.G_.SimpleActionGroup_new()

@test isa(g,GSimpleActionGroup)
@test [] == GObjects.list_actions(GActionGroup(g))

enabled_changed = Ref(false)

function enabled_changed_cb1(ac, p)
    enabled_changed[] = true
    nothing
end
signal_connect(enabled_changed_cb1, a, "notify::enabled")
a.enabled = true
@test enabled_changed[]

function enabled_changed_cb(ptr, pspec, ref)
    ref[] = true
    nothing
end
on_notify(enabled_changed_cb, a, :enabled, enabled_changed)
a.enabled = true

@test enabled_changed[] == true

enabled_changed[] = false
signal_emit(a, "notify::enabled", Nothing, Ptr{GParamSpec}(C_NULL))
@test enabled_changed[] == true

action_added = Ref(false)

function action_added_cb(action_group, action_name)
    action_added[] = true
end

id = signal_connect(action_added_cb, g, "action_added")

@test action_added[] == false
push!(g,a)
@test action_added[] == true

@test GObjects.signal_handler_is_connected(g, id)
GObjects.signal_handler_disconnect(g, id)
@test !GObjects.signal_handler_is_connected(g, id)

@test ["do-something"] == GObjects.list_actions(GActionGroup(g))

delete!(g, "do-something")

end

@testset "add action" begin
g=GObjects.G_.SimpleActionGroup_new()
refset=Ref(false)

function cb(ac,va)
    refset[] = true
end

@test g["new-action"] === nothing

ac = add_action(GActionMap(g), "new-action", cb)

@test g["new-action"] == ac

GObjects.activate(ac)
@test refset[]

add_action(GActionMap(g), "new-action-with-parameter", Bool, cb)

end

@static if can_use_closure_cfunction()
    @testset "add action cfunction" begin
    g=GObjects.G_.SimpleActionGroup_new()
    extra_arg_ref=Ref(0)

    action_added = Ref(false)

    function action_added_cb2(action_group, action_name, extra_arg)
        action_added[] = true
        extra_arg_ref[] = extra_arg
        nothing
    end

    # test the more sophisticated `signal_connect`
    GObjects.on_action_added(action_added_cb2, g, 3)
    end
end


@testset "add stateful action" begin

g=GObjects.G_.SimpleActionGroup_new()

function cb(ac,va)
    nothing
end

a5 = add_stateful_action(GActionMap(g), "new-action3", true, cb)
@test a5.state == GVariant(true)
GObjects.set_state(a5, false)
@test a5.state == GVariant(false)

a5 = add_stateful_action(GActionMap(g), "new-action3-par", Bool, true, cb)

@test keys(g) == ["new-action3", "new-action3-par"]

@test_throws ArgumentError add_stateful_action(GActionMap(g), "new-action5", String, cb, cb)
@test g["new-action5"] === nothing

end

@static if can_use_closure_cfunction()
    @testset "add stateful action cfunction" begin

    g=GObjects.G_.SimpleActionGroup_new()

    function cb2(a,v,user_data)
        nothing
    end

    add_stateful_action(GActionMap(g), "new-action4", true, cb2, 5)
    end
end

@testset "interface equality" begin
    a = GSimpleAction("a")
    b = GSimpleAction("a")
    ia = GAction(a)
    @test ia == a
    @test a == ia
    @test ia == GAction(a)
    @test GAction(ia) == a
    @test a != b
    @test ia != b
    @test b != ia
    @test ia != GAction(b)
    @test isequal(ia, a)
    @test hash(ia) == hash(a) == hash(GAction(ia))

    g = GSimpleActionGroup()
    @test GActionGroup(g) == GActionMap(g)
    @test GActionGroup(g) != a

    @test Dict{GObject,Int}(a => 1)[ia] == 1
    @test Dict{GObject,Int}(ia => 1)[a] == 1
    @test length(Set{GObject}([a, ia, b])) == 2
end

@testset "signal_connect keeps a closure alive" begin
    a = GSimpleAction("a")
    count = Ref(0)
    @noinline connect(a, count) = signal_connect((args...) -> (count[] += 1; nothing), a, "notify::enabled",
                                                 Nothing, (Ptr{GParamSpec},))
    connect(a, count)
    GC.gc()
    a.enabled = false
    @test count[] == 1
end

@testset "signal_connect keeps user_data alive" begin
    a = GSimpleAction("a")
    received = Ref("")
    on_enabled(::Ptr, ::Ptr, user_data) = (received[] = user_data.name; nothing)
    @noinline connect(cb, a) = signal_connect(cb, a, "notify::enabled", Nothing, (Ptr{GParamSpec},);
                                              user_data = GSimpleAction("other"))
    connect(on_enabled, a)
    for _ in 1:3
        GC.gc()
        GObjects.run_delayed_finalizers()
    end
    a.enabled = false
    @test received[] == "other"

    # pointers are passed through unchanged
    pointer_received = Ref(C_NULL)
    on_pointer(::Ptr, ::Ptr, user_data) = (pointer_received[] = user_data; nothing)
    b = GSimpleAction("b")
    signal_connect(on_pointer, a, "notify::enabled", Nothing, (Ptr{GParamSpec},); user_data = Ptr{Cvoid}(b.handle))
    a.enabled = true
    @test pointer_received[] == Ptr{Cvoid}(b.handle)
end

@testset "signal_connect with an interface" begin
    a = GSimpleAction("a")
    received = Ref{Any}(nothing)
    count = Ref(0)
    on_enabled(::Ptr, ::Ptr, user_data) = (received[] = user_data; count[] += 1; nothing)
    id = signal_connect(on_enabled, GAction(a), "notify::enabled", Nothing, (Ptr{GParamSpec},))
    a.enabled = false
    @test received[] === a
    signal_handler_disconnect(a, id)
    a.enabled = true
    @test count[] == 1

    b = GSimpleAction("b")
    signal_connect(on_enabled, a, "notify::enabled", Nothing, (Ptr{GParamSpec},); user_data = GAction(b))
    a.enabled = false
    @test received[] === b
end

@testset "GListStore" begin

a=GObjects.G_.SimpleAction_new("do-something",nothing)
l = GListStore(:GSimpleAction)
@test length(l)==0
push!(l, a)
@test length(l)==1
@test l[1]==a
@test_throws BoundsError l[2]

push!(l, GObjects.G_.SimpleAction_new("do-something",nothing))

l2=[i for i in l]
@test length(l2)==2

@test eltype(l) === GObject
@test collect(l) isa Vector{GObject}
@test collect(GListModel(l)) isa Vector{GObject}
@test length(collect(l)) == 2

deleteat!(l,1)
@test length(l)==1

empty!(l)
@test length(l)==0

push!(l, GObjects.GSimpleAction("do-something-else"))
    pushfirst!(l, GObjects.GSimpleAction("do-something"))
    @test l[1].name == "do-something"
    @test length(l)==2
    insert!(l, 2, GObjects.GSimpleAction("do-yet-another-thing"))
    @test l[2].name == "do-yet-another-thing"
    @test l[end].name == "do-something-else"
    @test length(l)==3
    show(IOBuffer(), l)
    @test keys(l) == 1:3
end

@testset "gvariant" begin

types=[UInt8,Int16,UInt16,Int32,UInt32,Int64,UInt64,Float64,Bool]

for t=types
    r=rand(t)
    gv=GObjects.GVariant(t,r)

    @test gv[t]==r
    @test GObjects.GVariantType(t) == GObjects.G_.get_type(gv)
end

gv1 = GObjects.GVariant(UInt8,1)
gv2 = GObjects.GVariant(UInt8,2)

@test gv1 != gv2
@test gv1 < gv2
@test gv1 <= gv2
@test gv2 > gv1
@test gv2 >= gv1

# test string
gvs = GVariant("test")
@test gvs[String] == "test"

# test tuples
gvt = GObjects.GVariant((true,3,6.5,"foo"))
@test GObjects.GVariantType(Tuple{Bool,Int,Float64,String}) == GObjects.G_.get_type(gvt)
@test gvt[Tuple{Bool,Int,Float64,String}] == (true,3,6.5,"foo")
show(IOBuffer(), GObjects.GVariantType(Any))
@test_throws ErrorException show(IOBuffer(), GObjects.GVariantType(Float16))

end

@testset "gvariant hashing and ordering" begin

for x in (true, 3, 6.5, NaN, "foo", (true, 3, "foo"))
    @test isequal(GVariant(x), GVariant(x))
    @test hash(GVariant(x)) == hash(GVariant(x))
end
# equality takes the type into account
@test GVariant(Int32(3)) != GVariant(Int64(3))
@test length(Set([GVariant(Int32(3)), GVariant(Int64(3)), GVariant(Int64(3))])) == 2
@test Dict(GVariant("a") => 1)[GVariant("a")] == 1
@test Dict(GObjects.GVariantType(Bool) => 1)[GObjects.GVariantType(Bool)] == 1

@test [gv[Int] for gv in sort([GVariant(i) for i in (3, -1, 2)])] == [-1, 2, 3]
@test [gv[String] for gv in sort([GVariant(s) for s in ("b", "a", "c")])] == ["a", "b", "c"]
@test isequal([gv[Float64] for gv in sort([GVariant(x) for x in (NaN, 1.0, -Inf)])], [-Inf, 1.0, NaN])
@test !(GVariant(NaN) < GVariant(1.0))
@test !(GVariant(1.0) < GVariant(NaN))

for op in (<, <=, isless)
    @test_throws ArgumentError op(GVariant(1), GVariant("a"))
    @test_throws ArgumentError op(GVariant(Int32(1)), GVariant(Int64(1)))
    @test_throws ArgumentError op(GVariant((1, 2)), GVariant((1, 3)))
end

end

@testset "GListStore item type" begin
    # GLib has not registered this type yet, and its name is not visible in `Main`
    @test GObjects.g_type_from_name(:GPropertyAction) == 0
    @test GListStore(GObjects.GPropertyAction) isa GListStore

    for T in (GSimpleAction, GObjects.GSimpleActionLeaf, GObjects.GAction)
        ls = GListStore(T)
        push!(ls, GSimpleAction("a"))
        @test length(ls) == 1
    end
    @test_throws ErrorException GListStore(Int)
end

@testset "GListStore invalid indices" begin

a = GSimpleAction("a")
ls = GListStore(:GSimpleAction)
@test_throws BoundsError ls[1]
push!(ls, a)
for i in (0, 2)
    @test_throws BoundsError ls[i]
    @test_throws BoundsError GListModel(ls)[i]
    @test_throws BoundsError deleteat!(ls, i)
end
@test_throws BoundsError insert!(ls, 0, a)
@test_throws BoundsError insert!(ls, 3, a)
insert!(ls, 2, GSimpleAction("b"))
@test [x.name for x in ls] == ["a", "b"]

end

@testset "invalid signals and properties" begin

a = GSimpleAction("a")
f(args...) = nothing

for sig in ("nope", :nope, "activate::x", "notify::nope")
    @test_throws ArgumentError signal_connect(f, a, sig)
    @test_throws ArgumentError signal_connect(f, a, sig, Nothing, ())
end
@test_throws "GSimpleAction has no signal \"nope\"" signal_connect(f, a, "nope")
@test_throws ArgumentError on_notify(f, a, :nope)
@test_throws ArgumentError signal_emit(a, "nope", Nothing)

# "_" can be used in place of "-" in the names of signals and properties
b = GObjects.G_.SimpleAction_new_stateful("b", nothing, GVariant(true))
count = Ref(0)
increment(args...) = (count[] += 1; nothing)
@test signal_connect(f, b, "change_state") != 0
signal_connect(increment, b, "notify::state_type")
on_notify(increment, b, :state_type)
on_notify(increment, b, "state-type")
ccall((:g_object_notify, GObjects.libgobject), Cvoid, (Ptr{GObject}, Cstring), b, "state-type")
@test count[] == 3

@test_throws "property \"nope\" of GSimpleAction does not exist" a.nope
@test_throws ArgumentError GObjects.get_gobject_property(a, :nope, String)
@test_throws ArgumentError a.nope = 1
@test_throws ArgumentError a.nope = nothing
@test_throws ArgumentError GObjects.propertyinfo(a, :nope)
@test_throws "is not writable" a.state_type = 1
@test_throws "can only be set when the object is constructed" a.name = "z"
@test_throws "cannot be set to a value of type String" a.enabled = "abc"
@test a.enabled
a.enabled = 0  # numbers can be converted
@test !a.enabled

end

@testset "GErrorException message" begin

e = try
    GObjects.G_.get_double(GObjects.G_.KeyFile_new(), "group", "key")
catch e
    e
end
@test e isa GErrorException
msg = sprint(showerror, e)
@test occursin(e.message, msg)
@test occursin("g-key-file-error-quark, code $(e.code)", msg)
@test_throws "Cannot construct GObjectLeaf" GObjects.GObjectLeaf(Ptr{GObject}(C_NULL))

end
