using GObjects, Test

# The hook is called by GLib with an array of GValues and its length.
@testset "Emission hook" begin
    action = GSimpleAction("test")
    signal_connect((args...) -> nothing, action, "activate") # not emitted without a handler
    seen = []
    function hook(hint, n, values)
        push!(seen, (n, length(values), values[1].g_type))
        false # remove the hook
    end
    signal_id = ccall((:g_signal_lookup, GObjects.libgobject), Cuint, (Cstring, Csize_t),
                      "activate", GObjects.g_type(GSimpleAction))
    cfunc = @cfunction(GObjects.GSignalEmissionHook, Cint,
                       (Ptr{GObjects._GSignalInvocationHint}, Cuint, Ptr{GObjects._GValue}, Ref{Function}))
    ref, deref = GObjects.gc_ref_closure(hook)
    ccall((:g_signal_add_emission_hook, GObjects.libgobject), Culong,
          (Cuint, UInt32, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}), signal_id, 0, cfunc, ref, deref)
    GObjects.G_.activate(GAction(action), nothing)
    GObjects.G_.activate(GAction(action), nothing)
    # the values are the object and the parameter of the signal
    @test length(seen) == 1
    @test seen[1][1:2] == (2, 2)
    @test seen[1][3] == GObjects.g_type(GSimpleAction)
end
