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

@testset "Indexing" begin
    RGB = GdkPixbufs.RGB
    pixels = [RGB(i, j, 0) for i in 1:10, j in 1:8]
    pb = GdkPixbuf(10, 8, false)
    pb[:, :] = pixels

    for a in (pb, convert(GdkPixbufs.MatrixStrided, pb))
        @test a[2, 3] == RGB(2, 3, 0)
        @test a[end, end] == a[10, 8] == RGB(10, 8, 0)
        @test a[begin, begin] == RGB(1, 1, 0)
        @test a[:, :] == pixels
        for I in ((2:4, 3:5), (1:3, 2), (4, :), (:, 8), (10:-3:1, [1, 8]), (1:0, 1:2), (Int32(3), 0x04))
            @test a[I...] == pixels[I...]
        end
        for I in ((0, 1), (11, 1), (1, 0), (1, 9), (0:2, 1), (1:2, 7:9), (11, :))
            @test_throws BoundsError a[I...]
            @test_throws BoundsError a[I...] = pixels[1, 1]
        end
    end

    color = RGB(1, 2, 3)
    pb[2:3, end] = color
    pixels[2:3, end] .= Ref(color)
    pb[1, :] = colorant"red"
    pixels[1, :] .= Ref(RGB(0xff, 0, 0))
    pb[5:6, 5:6] = fill(color, 2, 2)
    pixels[5:6, 5:6] = fill(color, 2, 2)
    pb[:, 7] = pixels[:, 1]
    pixels[:, 7] = pixels[:, 1]
    @test pb[:, :] == pixels
    @test_throws DimensionMismatch pb[1:3, 1:3] = fill(color, 2, 2)
end

@testset "slice" begin
    RGB = GdkPixbufs.RGB
    pixels = [RGB(i, j, 0) for i in 1:10, j in 1:8]
    pb = GdkPixbuf(10, 8, false)
    pb[:, :] = pixels

    sub = slice(pb, 3:10, 2:4)
    @test size(sub) == (8, 3)
    @test sub[:, :] == pixels[3:10, 2:4]
    @test size(slice(pb, 5, 1:3)) == (1, 3)

    # the pixels are shared
    sub[1, 1] = RGB(0xff, 0, 0)
    @test pb[3, 2] == RGB(0xff, 0, 0)

    for I in ((3:11, 1:2), (0:2, 1:2), (1:2, 8:9), (11, 1))
        @test_throws BoundsError slice(pb, I...)
    end
    @test_throws ArgumentError slice(pb, 1:0, 1:2)
    @test_throws MethodError slice(pb, 1:2:5, 1:2)
end

@testset "Construction from an array" begin
    (; RGB, RGBA) = GdkPixbufs
    m3 = [RGB(i, j, 0) for i in 1:10, j in 1:6]
    m4 = [RGBA(i, j, 0, 5) for i in 1:10, j in 1:6]

    # alpha is determined by the element type
    for (m, alpha) in ((m3, false), (m4, true))
        for pb in (GdkPixbuf(m), GdkPixbuf(m, alpha))
            @test eltype(pb) == eltype(m)
            @test pb[:, :] == m
        end
        @test_throws ArgumentError GdkPixbuf(m, !alpha)
    end

    # the memory is shared
    pb = GdkPixbuf(m3)
    pb[1, 1] = RGB(9, 9, 9)
    @test m3[1, 1] == RGB(9, 9, 9)

    # colors with the same layout
    pb = GdkPixbuf(fill(Colors.RGB{Colors.N0f8}(1, 0, 0), 4, 3))
    @test pb[:, :] == fill(RGB(0xff, 0, 0), 4, 3)
    pb = GdkPixbuf(fill(Colors.RGBA{Colors.N0f8}(1, 0, 0, 1), 4, 3))
    @test pb[:, :] == fill(RGBA(0xff, 0, 0, 0xff), 4, 3)

    # raw channels
    raw = UInt8[c + 10x + 100y for c in 1:3, x in 0:3, y in 0:1]
    pb = GdkPixbuf(reshape(raw, 12, 2))
    @test size(pb) == (4, 2)
    @test pb[2, 1] == RGB(11, 12, 13)
    @test pb[1, 2] == RGB(101, 102, 103)
    @test size(GdkPixbuf(zeros(UInt8, 12, 2), true)) == (3, 2)
    @test_throws ArgumentError GdkPixbuf(zeros(UInt8, 10, 2))

    # views
    @test GdkPixbuf(view(m3, 2:5, 2:4))[:, :] == m3[2:5, 2:4]
    @test GdkPixbuf(view(m3, :, 1:2:5))[:, :] == m3[:, 1:2:5]
    @test GdkPixbuf(view(m3, 3:3, :))[:, :] == m3[3:3, :]
    @test GdkPixbuf(view(m3, :, 6:6))[:, :] == m3[:, 6:6]
    @test_throws ArgumentError GdkPixbuf(view(m3, 1:2:9, :))
    @test_throws ArgumentError GdkPixbuf(view(m3, :, 6:-1:1))
    @test_throws ArgumentError GdkPixbuf(view(m3, [1, 3], :))
    @test_throws ArgumentError GdkPixbuf(permutedims(m3)')
    @test_throws ArgumentError GdkPixbuf(PermutedDimsArray(m3, (2, 1)))

    for T in (Float64, Colors.RGB{Float32}, Colors.ARGB32, Colors.RGB24, Colors.BGR{Colors.N0f8})
        @test_throws ArgumentError GdkPixbuf(zeros(T, 12, 2))
    end
    @test_throws ArgumentError GdkPixbuf(Matrix{RGB}(undef, 0, 3))
    @test_throws MethodError GdkPixbuf(zeros(UInt8, 3, 4, 2))
end

@testset "Construction with a size" begin
    @test size(GdkPixbuf(4, 3)) == (4, 3)
    @test eltype(GdkPixbuf(4, 3)) == GdkPixbufs.RGBA
    @test eltype(GdkPixbuf(4, 3, false)) == GdkPixbufs.RGB
    @test_throws ArgumentError GdkPixbuf(0, 3)
    @test_throws ArgumentError GdkPixbuf(3, -1)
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

if VERSION >= v"1.11"
@testset "Public names" begin
    @test all(name -> Base.ispublic(GdkPixbufs, name), (:GdkPixbuf, :G_, :RGB, :RGBA))
    @test !Base.ispublic(GdkPixbufs, :MatrixStrided)
end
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
