using GObjects
using Test

@testset "gsettings" begin

source = GObjects.G_.SettingsSchemaSource_new_from_directory(joinpath(@__DIR__, "schemas"), nothing, true)
schema = GObjects.G_.lookup(source, "org.juliagtk.GObjects.test", false)
backend = GObjects.G_.memory_settings_backend_new()
gs = GObjects.G_.Settings_new_full(schema, backend, nothing)

@test Set(keys(gs)) == Set(["name", "enabled", "scale", "count", "limit", "offset", "size"])
@test haskey(gs, "name")
@test !haskey(gs, "missing")

@testset "$key" for (key, T, default, new) in (
        ("name", String, "hello", "goodbye"),
        ("enabled", Bool, true, false),
        ("scale", Float64, 1.5, 2.25),
        ("count", Int32, Int32(-3), Int32(4)),
        ("limit", UInt32, UInt32(7), UInt32(8)),
        ("offset", Int64, -5000000000, 6000000000),
        ("size", UInt64, UInt64(5000000000), UInt64(6000000000)),
    )
    @test gs[key, T] === default
    gs[key] = new
    @test gs[key, T] === new
end

@test_throws KeyError gs["missing", String]
@test_throws KeyError gs["missing"] = "value"

end
