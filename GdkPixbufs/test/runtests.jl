module GdkPixbufsTestModule
using Test, GdkPixbufs, Colors
using GdkPixbufs: GObjects

@testset "pixbuf" begin

pb=GdkPixbufs.G_.Pixbuf_new(0,false,8,300,300)
@test isa(pb,GdkPixbufs.GdkPixbuf)

@test 300 == width(pb)

x=fill(GdkPixbufs.RGB(0xff,0xff,0xff),(3,3))
pb[1:3,1:3]=x
@test pb[1,1] == GdkPixbufs.RGB(0xff,0xff,0xff)
@test pb[1,3] == GdkPixbufs.RGB(0xff,0xff,0xff)
@test pb[1,4] != GdkPixbufs.RGB(0xff,0xff,0xff)
@test pb[3,1] == GdkPixbufs.RGB(0xff,0xff,0xff)
@test pb[4,1] != GdkPixbufs.RGB(0xff,0xff,0xff)

formats = GdkPixbufs.G_.get_formats()
@test "png" in [unsafe_string(f.name) for f in formats]

pb[1,1]=colorant"blue"
@test pb[1,1] == GdkPixbufs.RGB(0,0,0xff)

cs = GdkPixbufs.G_.get_colorspace(pb)

end

@testset "MatrixStrided" begin
    RGB = GdkPixbufs.RGB
    a = GdkPixbufs.MatrixStrided(RGB; width = 5, height = 4)
    @test size(a) == (5, 4)
    @test a.rowstride == 16
    fill!(a, RGB(1, 2, 3))
    @test all(==(RGB(1, 2, 3)), a[1:5, 1:4])
    a[5, 4] = RGB(4, 5, 6)
    @test a[5, 4] == RGB(4, 5, 6)
    @test a[4, 4] == RGB(1, 2, 3)
    a[1:2, 1:2] = fill(RGB(7, 8, 9), 2, 2)
    @test a[2, 2] == RGB(7, 8, 9)
    @test a[3, 2] == RGB(1, 2, 3)

    # frees the memory
    finalize(a)

    b = GdkPixbufs.MatrixStrided(RGB; rowstride = 20, width = 5, height = 4)
    @test b.nbytes == 75
end

const nfreed = Ref(0)
count_freed(::Ptr{Cvoid}, ::Ptr{Cvoid}) = (nfreed[] += 1; nothing)

@noinline function pixel_view()
    pb = GdkPixbuf(10, 10, false)
    fill!(pb, GdkPixbufs.RGB(7, 7, 7))
    ccall((:g_object_weak_ref, GObjects.libgobject), Cvoid, (Ptr{GObjects.GObject}, Ptr{Cvoid}, Ptr{Cvoid}),
          pb, @cfunction(count_freed, Cvoid, (Ptr{Cvoid}, Ptr{Cvoid})), C_NULL)
    convert(GdkPixbufs.MatrixStrided, pb)
end

# unreferencing a GObject from a finalizer may be deferred to the main loop
function collect_garbage()
    for _ in 1:5
        GC.gc()
        sleep(0.01)
        ccall((:g_main_context_iteration, GObjects.libglib), Cint, (Ptr{Cvoid}, Cint), C_NULL, false)
    end
end

@testset "Pixel view keeps its pixbuf alive" begin
    nfreed[] = 0
    views = [pixel_view() for _ in 1:10]
    collect_garbage()
    @test nfreed[] == 0
    # reading the pixels is only safe if the pixbufs are alive
    nfreed[] == 0 && @test all(a -> a[10, 10] == GdkPixbufs.RGB(7, 7, 7), views)
    empty!(views)
    collect_garbage()
    @test nfreed[] > 0
end

@testset "Transparent pixbuf" begin
icon = Matrix{GdkPixbufs.RGBA}(undef, 40, 20)
fill!(icon, GdkPixbufs.RGBA(0,0xff,0, 0xff))
icon[5:end-5, 3:end-3] .= Ref(GdkPixbufs.RGBA(0,0,0xff,0x80))
pb=GdkPixbuf(icon, true)
@test eltype(pb) == GdkPixbufs.RGBA

icon[1,1] = colorant"red"
@test icon[1,1] == GdkPixbufs.RGBA(0xff,0,0,0xff)
end

# Loading GdkPixbufs in this process created the loader cache, so the new process finds an existing one.
@testset "Loaders with an existing cache" begin
if GObjects.libdir == ""
    code = """
        using GdkPixbufs
        foreach(f -> println(unsafe_string(f.name)), GdkPixbufs.G_.get_formats())
        if "svg" in ARGS
            path = joinpath(mktempdir(), "test.svg")
            write(path, "<svg xmlns='http://www.w3.org/2000/svg' width='12' height='7'/>")
            println(size(GdkPixbuf(path)))
        end
        """
    svg = GdkPixbufs.Librsvg_jll.is_available()
    cmd = `$(Base.julia_cmd()) --startup-file=no -e $code $(svg ? "svg" : "")`
    # The module file set by this process must not be inherited. `withenv` is used because a command
    # with its own environment prints all of it if the process fails.
    output = withenv("GDK_PIXBUF_MODULE_FILE" => nothing,
                     "JULIA_PROJECT" => Base.active_project(),
                     "JULIA_LOAD_PATH" => join(LOAD_PATH, Sys.iswindows() ? ';' : ':')) do
        readlines(cmd)
    end
    @test "gif" in output
    @test "tiff" in output
    if svg
        @test "svg" in output
        @test "(12, 7)" in output
    end
end
end

end
