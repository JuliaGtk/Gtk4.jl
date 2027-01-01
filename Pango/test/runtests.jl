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

    width,height=size(l)

    @test logical.width == width
    @test logical.height == height

    fd=Pango.font_description(l)

    Pango.text(l, SubString(text, 1, 4))
    @test Pango.text(l) == "I am"
    Pango.text(l, "")
    @test Pango.text(l) == ""
    @test_throws ArgumentError Pango.text(l, "a\0b")
end

@testset "markup" begin
    l = PangoLayout(PangoContext(Pango.default_font_map()))
    Pango.text(l, "big")
    plain = size(l)
    Pango.markup(l, "<span size='xx-large'>big</span>")
    @test Pango.text(l) == "big"
    large = size(l)
    @test large[2] > plain[2]

    for (str, msg) in (("<b>bold", "markup"), ("salt & pepper", "&amp;"), ("<nosuchtag>a</nosuchtag>", "nosuchtag"))
        err = try
            Pango.markup(l, str)
            nothing
        catch e
            e
        end
        @test err isa Pango.GLib.GErrorException
        @test occursin(msg, sprint(showerror, err))
        @test Pango.text(l) == "big"
        @test size(l) == large
    end
    @test_throws ArgumentError Pango.markup(l, "a\0b")

    Pango.markup(l, "salt &amp; pepper")
    @test Pango.text(l) == "salt & pepper"
    Pango.markup(l, "")
    @test Pango.text(l) == ""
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
    width, height = size(l)
    @test width > 0
    @test height > 0
    Pango.show_layout(cr, l)
    @test inked()

    ccall((:cairo_surface_destroy, libcairo), Cvoid, (Ptr{Cvoid},), surf)
end

@testset "font description" begin
    fd2 = PangoFontDescription("Sans")
    show(IOBuffer(), fd2)

    @test Pango.font_size(fd2) == 0
    Pango.font_size(fd2, 12*1024)
    @test Pango.font_size(fd2) == 12*1024
    @test !Pango.size_is_absolute(fd2)
    Pango.absolute_size(fd2, 20*1024)
    @test Pango.size_is_absolute(fd2)
    @test Pango.font_size(fd2) == 20*1024

    Pango.family(fd2, "Serif")
    @test Pango.family(fd2) == "Serif"

    fm=Pango.default_font_map()
    c=PangoContext(fm)
    c[fd2]
end

@testset "accessors" begin
    for name in (:set_fields, :family_static, :features_static, :variations_static,
                 :lines, :lines_readonly, :log_attrs, :log_attrs_readonly)
        @test !isdefined(Pango, name)
    end
    @test !hasmethod(length, Tuple{PangoLayoutLine})
    @test !hasmethod(size, Tuple{PangoFontDescription})
    @test !hasmethod(size, Tuple{PangoTabArray})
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
