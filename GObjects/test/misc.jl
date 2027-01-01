using GObjects, Base64

@testset "exports" begin
    for name in (:GObject, :GSimpleAction, :GDateTime, :signal_connect)
        @test Base.isexported(GObjects, name)
    end
    for name in (:GValue, :GSimpleActionLeaf, :GSourceFunc, :_GString, :GStringLike, :BusType,
                 :BindingFlags, :check_err, :start_main_loop, :get_gobject_property)
        @test isdefined(GObjects, name)
        @test !Base.isexported(GObjects, name)
        VERSION >= v"1.11" && @test Base.ispublic(GObjects, name)
    end
    # these belong to Gtk4
    for name in (:get_gtk_property, :set_gtk_property!, :gtk_propertynames)
        @test !isdefined(GObjects, name)
    end
end
using Test

# GBytes is an opaque GBoxed struct

@testset "bytes" begin

f=GObjects.G_.MappedFile_new("test.ini",false)
@test isa(f,GObjects.GBoxed)

b=GObjects.G_.get_bytes(f)
@test isa(b,GBytes)

a=zeros(UInt8,100)
b2=GObjects.G_.Bytes_new(a)

@test GObjects.G_.get_size(b2) == 100

d=GObjects.G_.get_data(b2)

end

@testset "misc" begin
    # test some of the more complicated GI-generated methods
    
    io = IOBuffer();
    iob64_encode = Base64EncodePipe(io);
    write(iob64_encode, "Hello!")
    close(iob64_encode);
    str = String(take!(io))

    d = GObjects.G_.base64_decode(str) # transfer full, returns array with a specified length
    @test String(d) == "Hello!"

    ba = GObjects.G_.byte_array_new()
    @test GObjects.get_length(ba) == 0
end

@testset "collected objects leave the preserve table" begin
    before = length(GObjects.gc_preserve_glib)
    for _ in 1:1000
        GSimpleAction("temporary")
    end
    GC.gc()
    GObjects.run_delayed_finalizers()
    @test length(GObjects.gc_preserve_glib) <= before + 10
end

@testset "objects looked up again can be collected" begin
    refcount(o) = unsafe_load(Ptr{Cuint}(o.handle + sizeof(Ptr{Cvoid})))
    GSimpleAction("first")  # registers the type used by the list store
    store = GListStore(:GSimpleAction)
    before = length(GObjects.gc_preserve_glib)
    @noinline fill_store(store) = for _ in 1:100; push!(store, GSimpleAction("held")); end
    fill_store(store)
    GC.gc()
    GObjects.run_delayed_finalizers()
    @test refcount(store[1]) == refcount(store[1])
    empty!(store)
    for _ in 1:3
        GC.gc()
        GObjects.run_delayed_finalizers()
    end
    @test length(GObjects.gc_preserve_glib) <= before + 10
end

# These run concurrently only if Julia was started with more than one thread.
@testset "wrappers are thread-safe" begin
    refcount(o) = unsafe_load(Ptr{Cuint}(o.handle + sizeof(Ptr{Cvoid})))
    table_is_consistent(d) = length(d) == count(_ -> true, d)

    @sync for _ in 1:8
        Threads.@spawn for i in 1:5000
            GSimpleAction("concurrent")
            i % 1000 == 0 && GC.gc(false)
        end
    end
    @test table_is_consistent(GObjects.gc_preserve_glib)

    # tasks wrapping the same pointers get the same wrappers, without leaking references
    store = GListStore(:GSimpleAction)
    for i in 1:200; push!(store, GSimpleAction("shared$i")); end
    # GListStore itself is not thread-safe, so only the wrapping is done concurrently
    pointers = [store[i].handle for i in 1:200]
    wrap(p) = convert(GObject, p, false)
    for _ in 1:20
        GC.gc()
        tasks = [Threads.@spawn(map(wrap, pointers)) for _ in 1:8]
        results = fetch.(tasks)
        @test all(r -> all(r .=== results[1]), results)
    end
    GC.gc()
    GObjects.run_delayed_finalizers()
    @test all(i -> refcount(store[i]) <= 2, 1:200)
    @test table_is_consistent(GObjects.gc_preserve_glib)
end

@testset "thread-bound objects are released on their thread" begin
    GObjects.run_delayed_finalizers()
    saved = GObjects.release_thread[]
    push!(GObjects.thread_bound_modules, GObjects)
    try
        GObjects.release_thread[] = 0  # no thread may release them
        before = length(GObjects.gc_preserve_glib)
        for _ in 1:1000
            GSimpleAction("bound")
        end
        GC.gc()
        GObjects.run_delayed_finalizers()
        @test length(GObjects.gc_preserve_glib) >= before + 900

        GObjects.release_thread[] = Threads.threadid()
        GObjects.run_delayed_finalizers()
        @test length(GObjects.gc_preserve_glib) <= before + 10
    finally
        pop!(GObjects.thread_bound_modules)
        GObjects.release_thread[] = saved
    end
end

@testset "an object that is its own user_data can be collected" begin
    before = length(GObjects.gc_preserve_glib)
    on_enabled(::Ptr, ::Ptr, user_data) = nothing
    @noinline connect(cb) = for _ in 1:100
        signal_connect(cb, GSimpleAction("self"), "notify::enabled", Nothing, (Ptr{GObjects.GParamSpec},))
    end
    connect(on_enabled)
    for _ in 1:3
        GC.gc()
        GObjects.run_delayed_finalizers()
    end
    @test length(GObjects.gc_preserve_glib) <= before + 10
end
