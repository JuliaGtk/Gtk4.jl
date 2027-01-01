using GObjects, Test

@testset "GIcon" begin
    G_ = GObjects.G_
    a = G_.ThemedIcon_new("folder")
    b = G_.ThemedIcon_new("folder")
    c = G_.ThemedIcon_new("edit-copy")

    # on the interface and on an object that implements it
    for f in (identity, GIcon)
        @test G_.equal(f(a), GIcon(b))
        @test !G_.equal(f(a), GIcon(c))
        @test G_.hash(f(a)) == G_.hash(f(b))
        @test G_.to_string(f(a)) isa String
        @test G_.equal(GIcon(G_.new_for_string(G_.to_string(f(a)))), GIcon(a))
        @test G_.equal(GIcon(G_.deserialize(G_.serialize(f(c)))), GIcon(c))
    end
end
