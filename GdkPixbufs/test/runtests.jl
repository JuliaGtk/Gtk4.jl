module GdkPixbufsTestModule
using Test, GdkPixbufs, Colors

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

@testset "Transparent pixbuf" begin
icon = Matrix{GdkPixbufs.RGBA}(undef, 40, 20)
fill!(icon, GdkPixbufs.RGBA(0,0xff,0, 0xff))
icon[5:end-5, 3:end-3] .= Ref(GdkPixbufs.RGBA(0,0,0xff,0x80))
pb=GdkPixbuf(icon, true)
@test eltype(pb) == GdkPixbufs.RGBA

icon[1,1] = colorant"red"
@test icon[1,1] == GdkPixbufs.RGBA(0xff,0,0,0xff)
end

end
