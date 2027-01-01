using GObjects, Test
using GObjects: GList, GSList

@testset "glist" begin

# pointers

g = GList(Ptr{GKeyFile})

@test_throws BoundsError g[1]

kf=GObjects.G_.KeyFile_new()
push!(g,kf.handle)

@test isa(g[1],Ptr{GKeyFile})
@test g[1]!=C_NULL

@testset "invalid indices" begin

for list in (GList(Int), GSList(Int))
    @test_throws ArgumentError pop!(list)
    @test_throws ArgumentError popfirst!(list)
    push!(list, 0)
    push!(list, 7)
    @test list == [0, 7]
    for i in (-1, 0, 3)
        @test_throws BoundsError list[i]
        @test_throws BoundsError list[i] = 1
        @test_throws BoundsError deleteat!(list, i)
    end
    @test_throws BoundsError insert!(list, 0, 1)
    @test_throws BoundsError insert!(list, 4, 1)
    insert!(list, 3, 8)
    @test list == [0, 7, 8]
end

end

@testset "string" begin

g = GList(String)

@test ndims(g)==1

@test isempty(g)

for i=1:10
    push!(g,string(i))
end

@test !isempty(g)

@test g[1]==string(1)
@test g[2]==string(2)

@test length(g)==10
@test g[end]==string(10)

for (i,item) = enumerate(g)
    @test string(i)==item
end

show(IOBuffer(), g)

g2=copy(g)

for (i,item) = enumerate(g2)
    @test string(i)==item
end

@test popfirst!(g2)==string(1)
@test length(g2)==9
@test pop!(g2)==string(10)
@test length(g2)==8

@test length(g)==10

insert!(g,8,string(25))
@test length(g)==11
@test g[8]==string(25)
@test g[9]==string(8)

pushfirst!(g,string(24))
@test length(g)==12
@test g[1]==string(24)
@test g[9]==string(25)

g[8]="hello"
@test g[8]=="hello"
@test g[9]==string(25)

reverse!(g)
@test g[end]==string(24)

g[2]="test"
@test g[2]=="test"
@test get(g,2,"default")=="test"

g3=copy(g)

append!(g2,g3)
@test length(g2)==20

empty!(g)
@test isempty(g)

# repeat above for GSList
g = GSList(String)

@test ndims(g)==1

@test isempty(g)

for i=1:10
    push!(g,string(i))
end

@test !isempty(g)

@test g[1]==string(1)
@test g[2]==string(2)

@test length(g)==10
@test g[end]==string(10)

for (i,item) = enumerate(g)
    @test string(i)==item
end

g2=copy(g)

for (i,item) = enumerate(g2)
    @test string(i)==item
end

@test popfirst!(g2)==string(1)
@test length(g2)==9
@test pop!(g2)==string(10)
@test length(g2)==8

@test length(g)==10

insert!(g,8,string(25))
@test length(g)==11
@test g[8]==string(25)
@test g[9]==string(8)

pushfirst!(g,string(24))
@test length(g)==12
@test g[1]==string(24)
@test g[9]==string(25)

g[8]="hello"
@test g[8]=="hello"
@test g[9]==string(25)

reverse!(g)
@test g[end]==string(24)

g[2]="test"
@test g[2]=="test"
@test get(g,2,"default")=="test"

g3=copy(g)

append!(g2,g3)
@test length(g2)==20

deleteat!(g2,4)
@test length(g2)==19

empty!(g)
@test isempty(g)

end

@testset "numbers" begin

g = GList(Int64)

@test ndims(g)==1

@test isempty(g)

for i=1:10
    push!(g,i)
end

@test !isempty(g)

@test g[1]==1
@test g[2]==2

@test length(g)==10
@test g[end]==10

for (i,item) = enumerate(g)
    @test i==item
end

g2=copy(g)

for (i,item) = enumerate(g2)
    @test i==item
end

empty!(g)
@test isempty(g)

# repeat above for SList
g = GSList(Int64)

@test ndims(g)==1

@test isempty(g)

for i=1:10
    push!(g,i)
end

@test !isempty(g)

@test g[1]==1
@test g[2]==2

@test length(g)==10
@test g[end]==10

for (i,item) = enumerate(g)
    @test i==item
end

g2=copy(g)

for (i,item) = enumerate(g2)
    @test i==item
end

empty!(g)
@test isempty(g)

end

@testset "boxed types and variants" begin

for list in (GList(GObjects.GDateTime), GSList(GObjects.GDateTime))
    push!(list, GObjects.G_.DateTime_new_from_unix_utc(0))
    push!(list, GObjects.G_.DateTime_new_from_unix_utc(7))
    GC.gc()
    last = list[2]
    @test [GObjects.G_.to_unix(x) for x in list] == [0, 7]
    empty!(list)
    @test isempty(list)
    @test GObjects.G_.to_unix(last) == 7
end

for list in (GList(GObjects.GVariant), GSList(GObjects.GVariant))
    push!(list, GObjects.GVariant(3))
    push!(list, GObjects.GVariant("a"))
    GC.gc()
    last = list[2]
    @test list[1][Int] == 3
    empty!(list)
    @test isempty(list)
    @test last[String] == "a"
end

end

@testset "Julia objects" begin

for list in (GList(Vector{Int}), GSList(Vector{Int}))
    push!(list, [1, 2])
    GC.gc()
    @test list[1] == [1, 2]
    empty!(list)
    @test isempty(list)
end

end

@testset "pointers" begin

g = GList(Ptr{Int64})

for i=1:10
    push!(g,Ptr{Int64}(i))
end

@test !isempty(g)
@test length(g)==10

empty!(g)
@test isempty(g)

g = GSList(Ptr{Int64})

for i=1:10
    push!(g,Ptr{Int64}(i))
end

@test !isempty(g)
@test length(g)==10

empty!(g)
@test isempty(g)


end

GC.gc()
end
