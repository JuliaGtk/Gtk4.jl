using GObjects
using Test

@testset "gsettings" begin

source = GObjects.G_.SettingsSchemaSource_new_from_directory(joinpath(@__DIR__, "schemas"), nothing, true)
schema = GObjects.G_.lookup(source, "org.juliagtk.GObjects.test", false)
backend = GObjects.G_.memory_settings_backend_new()
gs = GObjects.G_.Settings_new_full(schema, backend, nothing)

@test Set(keys(gs)) == Set(["name", "enabled", "scale", "count", "limit", "offset", "size", "percent", "tags"])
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

@testset "conversion to and from the schema type" begin
    gs["count"] = 5
    @test gs["count", Int] === 5
    @test gs["count", Float64] === 5.0
    gs["scale"] = 3
    @test gs["scale", Int] === 3
    gs["name"] = SubString("goodbye", 1, 4)
    @test gs["name", String] == "good"

    @test_throws InexactError gs["count"] = typemax(Int64)
    @test_throws InexactError gs["limit"] = -1
    @test_throws InexactError gs["count"] = 1.5
    @test_throws MethodError gs["count"] = "five"
    @test_throws MethodError gs["name", Int]
    @test gs["count", Int] === 5
    gs["scale"] = 1.5
    @test_throws InexactError gs["scale", Int]
end

@testset "rejected writes" begin
    gs["percent"] = 100
    @test_throws ArgumentError gs["percent"] = 101
    @test gs["percent", Int] === 100

    null_backend = GObjects.G_.null_settings_backend_new()
    readonly = GObjects.G_.Settings_new_full(schema, null_backend, nothing)
    @test readonly["name", String] == "hello"
    @test_throws ErrorException readonly["name"] = "goodbye"
end

@test_throws ErrorException gs["tags", String]
@test_throws KeyError gs["missing", String]
@test_throws KeyError gs["missing"] = "value"

end
