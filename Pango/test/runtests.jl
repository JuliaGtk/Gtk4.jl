module PangoTestModule
using Test, Pango
using Pango.GObjects: signal_connect, signal_handler_disconnect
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

@testset "lines and runs" begin
    l = PangoLayout(PangoContext(Pango.default_font_map()))
    @test length(Pango.lines(l)) == 1
    @test isempty(Pango.runs(l))

    # the blank line has no runs
    str = "first\n\nthird"
    Pango.text(l, str)
    lines = Pango.lines(l)
    runs = Pango.runs(l)
    @test isconcretetype(eltype(lines))
    @test isconcretetype(eltype(runs))
    @test length(lines) == Pango.line_count(l) == 3
    @test length(runs) == 2

    width, height = size(l)
    @test sum(x -> x.logical.height, lines) == height
    @test maximum(x -> x.logical.width, lines) == width
    @test lines[1].baseline == Pango.baseline(l)
    @test issorted([x.baseline for x in lines])
    @test [r.baseline for r in runs] == [lines[1].baseline, lines[3].baseline]
    @test [r.logical.width for r in runs] == [lines[1].logical.width, lines[3].logical.width]
    @test all(x -> x.logical.y <= x.baseline <= x.logical.y + x.logical.height, lines)
    @test all(r -> r.ink.width > 0, runs)

    line_range(x) = (s = unsafe_load(x.line.handle); (s.start_index, s.length))
    run_text(r) = (i = unsafe_load(unsafe_load(r.run.handle).item); str[i.offset+1:i.offset+i.length])
    @test line_range.(lines) == [(0, 5), (6, 0), (7, 5)]
    @test run_text.(runs) == ["first", "third"]

    # results outlive the text they came from, and the layout
    Pango.text(l, "something else")
    @test line_range.(lines) == [(0, 5), (6, 0), (7, 5)]
    @test run_text.(runs) == ["first", "third"]
    function from_temporary_layout()
        tmp = PangoLayout(PangoContext(Pango.default_font_map()))
        Pango.text(tmp, str)
        Pango.lines(tmp), Pango.runs(tmp)
    end
    lines, runs = from_temporary_layout()
    GC.gc(); GC.gc()
    @test line_range.(lines) == [(0, 5), (6, 0), (7, 5)]
    @test run_text.(runs) == ["first", "third"]

    Pango.markup(l, "plain <span size='xx-large'>large</span>")
    @test length(Pango.lines(l)) == 1
    runs = Pango.runs(l)
    @test length(runs) == 2
    @test runs[1].logical.height < runs[2].logical.height
    @test runs[2].logical.x == runs[1].logical.x + runs[1].logical.width
end

@testset "lists of structs" begin
    l = PangoLayout(PangoContext(Pango.default_font_map()))
    Pango.markup(l, "<b>bold</b> and <i>italic</i>")
    attrs = Pango.G_.get_attributes(Pango.attributes(l))
    @test [(Int(a.start_index), Int(a.end_index)) for a in attrs] == [(0, 4), (9, 15)]
    @test attrs[2].start_index == 9
    @test_throws BoundsError attrs[3]
    empty!(attrs)
    @test isempty(attrs)

    Pango.text(l, "one\ntwo")
    @test [(Int(x.start_index), Int(x.length)) for x in Pango.G_.get_lines_readonly(l)] == [(0, 3), (4, 3)]

    items = Pango.G_.itemize(Pango.context(l), "abc", 0, 3, PangoAttrList(), nothing)
    @test sum(x -> x.length, items) == 3
    empty!(items)
    @test isempty(items)
end

@testset "characters" begin
    ret, attrs, text, accel = Pango.G_.parse_markup("_Open <b>file</b>", -1, '_')
    @test ret
    @test text == "Open file"
    @test accel === 'O'
    @test length(Pango.G_.get_attributes(attrs)) == 2

    l = PangoLayout(PangoContext(Pango.default_font_map()))
    @test Pango.G_.set_markup_with_accel(l, "E_xit", -1, '_') === 'x'
    @test Pango.text(l) == "Exit"

    @test Pango.G_.is_zero_width('\u200b')
    @test !Pango.G_.is_zero_width('a')
    @test Pango.G_.unichar_direction('א') == Pango.Direction_RTL

    tabs = Pango.G_.TabArray_new(1, true)
    Pango.G_.set_decimal_point(tabs, 0, ',')
    @test Pango.G_.get_decimal_point(tabs, 0) === ','
end

@testset "bitfield structs" begin
    # sizes of the C structs
    @test sizeof(Pango._PangoGlyphVisAttr) == 4
    @test sizeof(Pango._PangoGlyphInfo) == 20
    @test sizeof(Pango._PangoLogAttr) == 4
    @test sizeof(Pango._PangoLayoutLine) == (Sys.WORD_SIZE == 64 ? 32 : 20)

    l = PangoLayout(PangoContext(Pango.default_font_map()))
    Pango.text(l, "a bc\nd")
    attrs = Pango.log_attrs(l)
    @test attrs == Pango.log_attrs_readonly(l)
    @test length(attrs) == length(Pango.text(l)) + 1
    # the last element is for the position after the text, which Pango treats as a paragraph separator
    @test findall(a -> a.is_white, attrs) == [2, 5, 7]
    @test findall(a -> a.is_word_start, attrs) == [1, 3, 6]
    @test findall(a -> a.is_word_end, attrs) == [2, 5, 7]
    @test findall(a -> a.is_mandatory_break, attrs) == [6, 7]
    @test :is_white in propertynames(attrs[1])
    @test_throws Exception attrs[1].not_a_field

    Pango.text(l, "aba")
    r = only(Pango.runs(l))
    glyphs = unsafe_load(unsafe_load(r.run.handle).glyphs)
    infos = [unsafe_load(glyphs.glyphs, i) for i in 1:glyphs.num_glyphs]
    @test length(infos) == 3
    @test infos[1].glyph == infos[3].glyph != infos[2].glyph
    @test sum(g -> g.geometry.width, infos) == r.logical.width
    @test all(g -> g.attr.is_cluster_start, infos)

    Pango.text(l, "one\nאב")
    for (x, dir) in zip(Pango.lines(l), (Pango.Direction_LTR, Pango.Direction_RTL))
        line = unsafe_load(x.line.handle)
        @test line.is_paragraph_start
        @test line.resolved_dir === dir
    end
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

@testset "font description fields" begin
    for (f, unset, value) in ((Pango.style, Pango.Style_NORMAL, Pango.Style_ITALIC),
                              (Pango.variant, Pango.Variant_NORMAL, Pango.Variant_SMALL_CAPS),
                              (Pango.weight, Pango.Weight_NORMAL, Pango.Weight_BOLD),
                              (Pango.stretch, Pango.Stretch_NORMAL, Pango.Stretch_CONDENSED),
                              (Pango.width, Pango.Width_NORMAL, Pango.Width_EXPANDED),
                              (Pango.gravity, Pango.Gravity_SOUTH, Pango.Gravity_EAST),
                              (Pango.color, Pango.FontColor_DONT_CARE, Pango.FontColor_REQUIRED))
        fd = PangoFontDescription("Sans")
        @test f(fd) === unset
        f(fd, value)
        @test f(fd) === value
    end
end

@testset "enum and flags types in G_" begin
    @test Pango.G_.FontColor === Pango.FontColor
    @test Pango.G_.RenderComponent === Pango.RenderComponent
    @test Pango.G_.FontType === Pango.Cairo.FontType
end

@testset "font description equality" begin
    a = PangoFontDescription("Sans Bold 12")
    b = PangoFontDescription("sans bold 12")
    @test a !== b
    @test a == b
    @test isequal(a, b)
    @test hash(a) == hash(b)
    @test hash(a, UInt(1)) == hash(b, UInt(1))
    @test hash(a, UInt(1)) != hash(a, UInt(2))

    d = Dict(a => 1)
    @test d[b] == 1
    d[b] = 2
    @test length(d) == 1
    @test length(unique([a, b])) == 1

    for str in ("Sans 12", "Sans Bold 13", "Serif Bold 12", "Sans Bold Italic 12")
        other = PangoFontDescription(str)
        @test a != other
        @test !haskey(d, other)
    end

    unset = PangoFontDescription()
    default = PangoFontDescription()
    Pango.weight(default, Pango.Weight_NORMAL)
    @test Pango.G_.get_set_fields(unset) != Pango.G_.get_set_fields(default)
    @test unset == default
    @test hash(unset) == hash(default)
end

@testset "accessors" begin
    for name in (:set_fields, :family_static, :features_static, :variations_static,
                 :lines_readonly)
        @test !isdefined(Pango, name)
    end
    @test !hasmethod(length, Tuple{PangoLayoutLine})
    @test !hasmethod(size, Tuple{PangoFontDescription})
    @test !hasmethod(size, Tuple{PangoTabArray})
end

@testset "public names" begin
    if VERSION >= v"1.11"
        public = filter(n -> Base.ispublic(Pango, n), names(Pango))
        @test all(n -> isdefined(Pango, n), public)
        for name in (:text, :width, :SCALE, :Alignment, :Alignment_CENTER)
            @test name in public
            @test !Base.isexported(Pango, name)
        end
    end
    docs = Base.Docs.meta(Pango)
    for name in (:PangoContext, :PangoLayout, :PangoFontDescription, :default_font_map, :font_size,
                 :lines, :markup, :runs, :show_layout, :text)
        @test haskey(docs, Base.Docs.Binding(Pango, name))
    end
end

@testset "GListModel methods in G_" begin
    G_ = Pango.G_
    fm = Pango.default_font_map()
    @test G_.get_n_items(fm) == length(fm) > 0
    @test G_.get_item(fm, 0) === fm[1]
    @test G_.get_item(fm, length(fm)) === nothing
    @test G_.get_item_type(fm) != 0

    family = fm[1]
    @test G_.get_n_items(family) == length(family) > 0
    @test G_.get_item(family, 0) === family[1]
    @test G_.get_item_type(family) != 0

    changes = []
    id = signal_connect(fm, "items-changed") do model, position, removed, added
        push!(changes, (position, removed, added))
        nothing
    end
    G_.items_changed(fm, 0, 0, 0)
    signal_handler_disconnect(fm, id)
    @test changes == [(0, 0, 0)]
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
        @test fm[begin] === fm[1]
        @test fm[end] === fm[length(fm)]
        fam=fm[1]
        if length(fam)>0
            @test fam[begin] === fam[1]
            @test fam[end] === fam[length(fam)]
        end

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
