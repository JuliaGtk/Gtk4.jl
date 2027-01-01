using Test

using GI

# Glib_jll does not include typelibs, so use the ones installed on the system.
GI.prepend_search_path("/usr/lib64/girepository-1.0")

@testset "GObject" begin

ns0=GI.GINamespace(:GLib,"2.0")
kf=ns0[:KeyFile]

@test GI.isopaque(kf)
show(ns0[:ucs4_to_utf16])

ns=GI.GINamespace(:Gio,"2.0")
e=ns[:Application]

@test GI.is_gobject(e)

show(e)

a=ns[:Action]
@test length(GI.get_properties(a))==5

show(ns[:AsyncReadyCallback])

# The order and the presence of other namespaces, such as GModule, depend on the GLib version.
deps = GI.get_dependencies(ns)
@test ["GObject-2.0","GLib-2.0"] ⊆ deps

deps = GI.get_immediate_dependencies(ns)
@test "GObject-2.0" in deps
@test deps ⊆ GI.get_dependencies(ns)

end

@testset "Characters" begin

ns=GI.GINamespace(:GLib,"2.0")
ex = string(GI.create_method(ns[:unichar_toupper]))
@test occursin("(UInt32,)", ex)
@test occursin("Char(ret)", ex)

end

@testset "Enum type names" begin

ns=GI.GINamespace(:GLib,"2.0")
@test occursin("UnicodeType(ret)", string(GI.create_method(ns[:unichar_type])))
GI.enum_type_names[(:GLib,:UnicodeType)] = :(Other.UnicodeType)
@test occursin("Other.UnicodeType(ret)", string(GI.create_method(ns[:unichar_type])))
delete!(GI.enum_type_names, (:GLib,:UnicodeType))

end

@testset "Caller-allocated arrays" begin

ns=GI.GINamespace(:Gio,"2.0")
read_method = only(filter(m -> GI.get_name(m) === :read, GI.get_methods(ns[:InputStream])))
@test_throws GI.NotImplementedError GI.create_method(read_method)

end

@testset "Array arguments of callbacks" begin

ns=GI.GINamespace(:GObject,"2.0")
ex = string(GI.decl(ns[:SignalEmissionHook]))
@test occursin(r"unsafe_wrap\(Vector\{_GValue\}, param_values, n_param_values\)", ex)

# a method gets the length from an output argument
ns=GI.GINamespace(:Gio,"2.0")
load_contents = only(filter(m -> GI.get_name(m) === :load_contents, GI.get_methods(ns[:File])))
@test occursin("m_length[]", string(GI.create_method(load_contents, :libgio)))

end

@testset "Interface helpers" begin

ns=GI.GINamespace(:Gio,"2.0")
function helpers(; kwargs...)
    exprs = Expr[]
    redirect_stdout(devnull) do
        GI.all_object_methods!(exprs, ns; liboverride = :libgio, kwargs...)
    end
    filter(s -> occursin(r"\(GIcon\(instance\)", s), string.(exprs))
end
@test any(contains("hash(GIcon(instance))"), helpers())
@test isempty(helpers(interface_skiplist = [:Icon]))
h = helpers(interface_method_skiplist = [:hash])
@test !isempty(h)
@test !any(contains("hash(GIcon(instance))"), h)
@test !any(contains("GLib.G_"), h)
h = helpers(interface_helper_skiplist = [:hash])
@test !isempty(h)
@test !any(contains("hash(GIcon(instance))"), h)

# the methods of an interface from GLib are in a different module
ns=GI.GINamespace(:Pango,"1.0")
get_item = only(filter(m -> GI.get_name(m) === :get_item, GI.get_methods(GI.GINamespace(:Gio,"2.0")[:ListModel])))
@test occursin("GLib.G_.get_item(GListModel(instance), _position)", string(GI.create_interface_method(get_item, ns[:FontMap])))

end

@testset "Constructor keyword arguments" begin
    ns=GI.GINamespace(:Gio,"2.0")
    has_kwargs(name) = all(contains("kwargs..."), string.(GI.get_constructors(ns[name])))
    @test has_kwargs(:SimpleAction)
    # its only properties are inherited from GSocketAddress
    @test isempty(GI.get_properties(ns[:NativeSocketAddress]))
    @test has_kwargs(:NativeSocketAddress)
    # has no properties
    @test !has_kwargs(:SimpleActionGroup)
end

@testset "Library names" begin

@test GI.symbol_from_lib("libpango-1.0.so.0") === :libpango
@test GI.symbol_from_lib("libpangocairo-1.0.so.0") === :libpangocairo
@test GI.symbol_from_lib("libpangoft2-1.0.so.0") === :libpangoft
@test GI.symbol_from_lib("libunknown.so.0") == "libunknown.so.0"

end

# Run the scripts in `gen` on a copy so that the generated code in the repository is left alone.
@testset "Code generation" begin

gen_dir = joinpath(@__DIR__, "..", "..", "gen")
libs = ["glib", "gobject", "gio", "cairo", "gdkpixbuf", "pango", "pangocairo", "graphene", "gsk", "gdk4", "gtk4"]

mktempdir() do dir
    tmp_gen = mkpath(joinpath(dir, "gen"))
    outs = [mkpath(joinpath(dir, pkg, "src", "gen")) for pkg in ("", "GObjects", "GdkPixbufs", "Pango")]
    for lib in libs
        cp(joinpath(gen_dir, "gen_$lib.jl"), joinpath(tmp_gen, "gen_$lib.jl"))
    end

    # Each library must be generated in its own Julia session.
    results = asyncmap(libs; ntasks = min(4, Sys.CPU_THREADS)) do lib
        log = joinpath(dir, "$lib.log")
        cmd = `$(Base.julia_cmd()) --startup-file=no --project=$(Base.active_project()) gen_$lib.jl`
        ok = success(pipeline(Cmd(cmd; dir = tmp_gen); stdout = log, stderr = log))
        ok || println("gen_$lib.jl failed:\n", read(log, String))
        ok
    end
    @testset "$lib" for (lib, ok) in zip(libs, results)
        @test ok
    end

    @testset "$out has output" for out in relpath.(outs, dir)
        @test !isempty(readdir(joinpath(dir, out)))
    end
    files = reduce(vcat, readdir.(outs; join = true))
    @testset "$(basename(f)) parses" for f in files
        ex = Meta.parseall(read(f, String); filename = f)
        @test !any(a -> Meta.isexpr(a, (:error, :incomplete)), ex.args)
    end
end

end
