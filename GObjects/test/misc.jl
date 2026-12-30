using GObjects, Base64

@testset "exports" begin
    for name in (:GObject, :GSimpleAction, :GDateTime, :signal_connect)
        @test Base.isexported(GObjects, name)
    end
    for name in (:GValue, :GSimpleActionLeaf, :GSourceFunc, :_GString, :GStringLike, :BusType,
                 :BindingFlags, :check_err, :start_main_loop, :get_gobject_property)
        @test isdefined(GObjects, name)
        @test !Base.isexported(GObjects, name)
        VERSION >= v"1.11" && @test Base.ispublic(GObjects, name)
    end
    # these belong to Gtk4
    for name in (:get_gtk_property, :set_gtk_property!, :gtk_propertynames)
        @test !isdefined(GObjects, name)
    end
end
using Test

# GBytes is an opaque GBoxed struct

@testset "bytes" begin

f=GObjects.G_.MappedFile_new("test.ini",false)
@test isa(f,GObjects.GBoxed)

b=GObjects.G_.get_bytes(f)
@test isa(b,GBytes)

a=zeros(UInt8,100)
b2=GObjects.G_.Bytes_new(a)

@test GObjects.G_.get_size(b2) == 100

d=GObjects.G_.get_data(b2)

end

@testset "misc" begin
    # test some of the more complicated GI-generated methods
    
    io = IOBuffer();
    iob64_encode = Base64EncodePipe(io);
    write(iob64_encode, "Hello!")
    close(iob64_encode);
    str = String(take!(io))

    d = GObjects.G_.base64_decode(str) # transfer full, returns array with a specified length
    @test String(d) == "Hello!"

    ba = GObjects.G_.byte_array_new()
    @test GObjects.get_length(ba) == 0
end
