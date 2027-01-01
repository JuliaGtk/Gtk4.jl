using GObjects
using GObjects: GBoxed, GValue, bytestring
using Test

@testset "gvalue" begin

gv = Ref(GValue())
@test_throws ErrorException gv[Any]
@test_throws ErrorException GObjects.settype!(gv,GBoxed)

types=[Int8,UInt8,Int16,UInt16,Int32,UInt32,Int64,UInt64,Float32,Float64,Bool]

for t=types
    r=rand(t)
    gv=GObjects.gvalue(r)

    @test gv[t]==r
    @test gv[Any]==r
end

r="a string"
gv=GObjects.gvalue(r)
@test gv[String]==r
@test gv[Any]==r

gvboxed=GObjects.gvalue(GKeyFile)
gvboxed[GKeyFile]=GObjects.G_.KeyFile_new()

kf=gvboxed[GKeyFile]
@test isa(kf,GKeyFile)

kf=GObjects.G_.KeyFile_new()
GObjects.G_.set_integer(kf,"group","myint",3)
gvboxed[GKeyFile]=kf
kf2=gvboxed[Any]
@test isa(kf2,GKeyFile)
@test GObjects.G_.get_integer(kf2,"group","myint")==3

# v[Any] finds boxed wrapper types by their GType name
@test all(t -> nameof(t) == GObjects.g_type_name(GObjects.g_type(t)), GObjects.gboxed_types)

kf3=gvboxed[GKeyFile]
@test isa(kf3,GKeyFile)
@test GObjects.G_.get_integer(kf3,"group","myint")==3

gvboxed=GObjects.gvalue(GString)
#gvboxed[GString]=GObjects.string_new("another string")

#s=gvboxed[GString]
#@test isa(s,GString)
#@test bytestring(s.str)=="another string"
@test bytestring("test")=="test"

gvobject=GObjects.gvalue(GObject)
gvobject[GObject]=GObjects.G_.SimpleAction_new("do-something",nothing)

obj=gvobject[GSimpleAction]
@test isa(obj,GSimpleAction)
obj=gvobject[Any]
@test isa(obj,GSimpleAction)

gvs=GObjects.gvalues(3.0,6)
@test Ref(gvs,1)[Any]==3.0
@test Ref(gvs,2)[Any]==6

gvstring = GObjects.gvalue("")
gvnum = GObjects.gvalue(3)

gvstring[] = gvnum
@test gvstring[String] == "3"

end

@testset "gvalue enums" begin

gv = GObjects.gvalue(GObjects.FileType_REGULAR)
@test gv[Any] === GObjects.FileType_REGULAR
@test gv[GObjects.FileType] === GObjects.FileType_REGULAR

# values that have no name in Julia are preserved
for x in (Int32(999), Int32(-1))
    value = reinterpret(GObjects.FileType, x)
    @test GObjects.gvalue(value)[Any] === value
end

flags = GObjects.BindingFlags_BIDIRECTIONAL | GObjects.BindingFlags_SYNC_CREATE
gv = GObjects.gvalue(flags)
@test gv[Any] === flags
@test gv[GObjects.BindingFlags] === flags

# bits that have no name in Julia are preserved
flags = reinterpret(GObjects.BindingFlags, 0x80000000)
@test GObjects.gvalue(flags)[Any] === flags

for family in (GObjects.BitFlag, GObjects.CEnum.Cenum)
    types = filter(T -> T <: family, collect(keys(GObjects._leaf_g_types)))
    @test !isempty(types)
    @test all(T -> GObjects._enum_type(GObjects.g_type(T)) === T, types)
end

a1 = GSimpleAction("a1")
a2 = GSimpleAction("a2")
b = bind_property(a1, :enabled, a2, :enabled, GObjects.BindingFlags_SYNC_CREATE)
@test b.flags === GObjects.BindingFlags_SYNC_CREATE
@test GObjects.get_gobject_property(b, :flags, GObjects.BindingFlags) === GObjects.BindingFlags_SYNC_CREATE

end

@testset "gobject properties" begin

action_name = "do-something"
a = GSimpleAction(action_name)
@test a.name == action_name
@test GObjects.get_gobject_property(a, "name") == action_name
@test GObjects.get_gobject_property(a, "name", String) == action_name
@test GObjects.get_gobject_property(a, "name", String) == action_name
@test GObjects.get_gobject_property(a, :name, String) == action_name

@test GObjects.get_gobject_property(a, :state, GVariant) === nothing

# types the property can and can't be converted to
@test GObjects.get_gobject_property(a, :enabled, Int) == 1
@test_throws ArgumentError GObjects.get_gobject_property(a, :name, Int)
@test_throws ArgumentError GObjects.get_gobject_property(a, :name, GObject)

# test that the property flags are reported correctly
propertyinfo_output(o, name) = mktemp() do path, io
    redirect_stdout(() -> GObjects.propertyinfo(o, name), io)
    close(io)
    read(path, String)
end
info = propertyinfo_output(a, :enabled)
@test occursin("Readable", info)
@test occursin("Writable", info)
@test !occursin("Construct only", info)
info = propertyinfo_output(a, Symbol("state-type"))
@test occursin("Readable", info)
@test !occursin("Writable", info)
@test occursin("name=\"do-something\"", repr(a))

# test AbstractString
astring = SubString("namerino", 1, 4)
@test GObjects.get_gobject_property(a, astring) == action_name
@test GObjects.get_gobject_property(a, astring, String) == action_name

a.enabled = true
@test a.enabled

astring = SubString("enablediddley", 1, 7)
GObjects.set_gobject_property!(a, astring, false)
@test a.enabled == false
GObjects.set_gobject_property!(a, astring, Bool, 1)

end

@testset "ownership of property values" begin

# A value read from a property must stay valid after the memory backing the property is
# released and reused, so allocate many values of the same size before checking it.
a = GSimpleAction("owned", Bool, "initial state")
read_type(a) = (a.parameter_type, GObjects.get_gobject_property(a, "parameter-type", GObjects.GVariantType))
types = read_type(a)
filler = [GObjects.GVariantType(Int32) for i = 1:1000]
@test all(==(GObjects.GVariantType(Bool)), types)

states = (a.state, GObjects.get_gobject_property(a, "state", GVariant))
GObjects.set_state(a, GVariant("replacement state"))
filler = [GVariant("replacement $i") for i = 1:1000]
@test all(s -> s[String] == "initial state", states)

# each value is released exactly once
for i = 1:1000
    a.parameter_type
    a.state
end
GC.gc()
@test a.parameter_type == GObjects.GVariantType(Bool)
@test a.state[String] == "replacement state"

@test GSimpleAction("stateless").parameter_type === nothing
@test GSimpleAction("stateless").state === nothing

end
