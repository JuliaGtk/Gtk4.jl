module PangoTestModule
using Test, Pango
using Pango.Cairo: cairoContext
using Cairo_jll: libcairo

@testset "layout" begin
    fm=Pango.default_font_map()
    c=PangoContext(fm)
    l=PangoLayout(c)
    text="I am a multiline\nchunk of text."
    Pango.text(l,text)
    @test Pango.line_count(l)==2
    @test Pango.text(l) == text

    a=Pango.attributes(l)

    ink,logical=Pango.extents(l)

    width,height=Pango.size(l)

    @test logical.width == width
    @test logical.height == height

    fd=Pango.font_description(l)

    Pango.text(l, SubString(text, 1, 4))
    @test Pango.text(l) == "I am"
    Pango.text(l, "")
    @test Pango.text(l) == ""
    @test_throws ArgumentError Pango.text(l, "a\0b")
end

@testset "drawing" begin
    # A8 surface: one byte of coverage per pixel
    w, h = 200, 50
    surf = ccall((:cairo_image_surface_create, libcairo), Ptr{Cvoid}, (Cint, Cint, Cint), 2, w, h)
    crptr = ccall((:cairo_create, libcairo), Ptr{cairoContext}, (Ptr{Cvoid},), surf)
    cr = cairoContext(crptr, true)

    function inked()
        ccall((:cairo_surface_flush, libcairo), Cvoid, (Ptr{Cvoid},), surf)
        data = ccall((:cairo_image_surface_get_data, libcairo), Ptr{UInt8}, (Ptr{Cvoid},), surf)
        stride = ccall((:cairo_image_surface_get_stride, libcairo), Cint, (Ptr{Cvoid},), surf)
        any(!iszero, unsafe_wrap(Array, data, stride*h))
    end

    l = PangoLayout(cr)
    Pango.show_layout(cr, l)
    @test !inked()

    Pango.text(l, "Hello")
    width, height = Pango.size(l)
    @test width > 0
    @test height > 0
    Pango.show_layout(cr, l)
    @test inked()

    ccall((:cairo_surface_destroy, libcairo), Cvoid, (Ptr{Cvoid},), surf)
end

@testset "font description" begin
    fd2 = PangoFontDescription("Sans")
    show(IOBuffer(), fd2)
    fm=Pango.default_font_map()
    c=PangoContext(fm)
    c[fd2]
end

@testset "families" begin

    fm=Pango.default_font_map()
    l=length(fm)
    i=0
    for fam in fm
        @test isa(fam, PangoFontFamily)
        i=i+1
    end
    @test l == i
    @test eltype(fm) === PangoFontFamily
    @test collect(fm) isa Vector{PangoFontFamily}

    for i in keys(fm)
        @test isa(fm[i], eltype(PangoFontMap))
    end

    if length(fm)>0
        l=length(fm[1])
        i=0
        for face in fm[1]
            @test isa(face,PangoFontFace)
            i=i+1
        end
        @test l == i
        if length(fm[1])>0
            @test isa(fm[1][1],PangoFontFace)
            @test collect(fm[1]) isa Vector{PangoFontFace}
        end

        for i in keys(fm[1])
            @test isa(fm[1][i], eltype(PangoFontFamily))
        end
    end

end

end
