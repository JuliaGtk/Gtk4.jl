using GObjects
using Test

# GMenu is a simple object with no properties
# Its constructor is "transfer full" unlike many Gtk constructors

@testset "gmenu" begin

m = GObjects.G_.Menu_new()

@test isa(m,GObject)
@test isa(m,GMenuModel)
@test isa(m,GMenu)

GObjects.G_.insert(m,0,"test","test-action")

@test 1 == GObjects.G_.get_n_items(m)
@test GObjects.G_.is_mutable(m)

GObjects.G_.freeze(m)

@test false == GObjects.G_.is_mutable(m)

i = GObjects.G_.MenuItem_new("test2","test2-action")
@test isa(i,GObject)
@test isa(i,GMenuItem)

end

@testset "gmenu array interface" begin
    label(i) = GObjects.G_.get_attribute_value(i, "label", nothing)[String]
    labels(m) = [label(i) for i in m]

    m = GMenu()
    @test isempty(m)
    @test collect(m) isa Vector{GMenuItem}
    @test_throws BoundsError m[1]

    push!(m, GMenuItem("b", "app.b"))
    pushfirst!(m, GMenuItem("a", "app.a"))
    @test insert!(m, 3, GMenuItem("d", "app.d")) === m
    insert!(m, 3, GMenuItem("c", "app.c"))
    @test length(m) == 4
    @test labels(m) == ["a", "b", "c", "d"]
    @test label(m[begin]) == "a"
    @test label(m[end]) == "d"
    @test [label(m[i]) for i in keys(m)] == labels(m)
    @test eltype(m) === GMenuItem
    @test collect(m) isa Vector{GMenuItem}

    # items are copies
    item = m[1]
    GObjects.G_.set_label(item, "changed")
    @test label(m[1]) == "a"

    # submenus are kept
    GObjects.submenu(m, "sub", GMenu())
    @test GObjects.G_.get_link(m[5], "submenu") isa GMenuModel
    @test GObjects.G_.get_link(m[1], "submenu") === nothing

    for i in (0, 6)
        @test_throws BoundsError m[i]
        @test_throws BoundsError deleteat!(m, i)
    end
    @test_throws BoundsError insert!(m, 0, item)
    @test_throws BoundsError insert!(m, 7, item)

    @test deleteat!(m, 2) === m
    @test labels(m) == ["a", "c", "d", "sub"]
    @test empty!(m) === m
    @test length(m) == 0
end
