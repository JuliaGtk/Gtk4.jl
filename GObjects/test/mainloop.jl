using GObjects, Test

@testset "mainloop" begin

task = GObjects.start_main_loop(true)
@test task isa Task
@test GObjects.start_main_loop() === task

# in a loop that was not started by `start_main_loop` there is no task to return
GObjects.pause_main_loop() do
    result = Ref{Any}(missing)
    g_timeout_add(1) do
        result[] = GObjects.start_main_loop()
        false
    end
    GObjects.g_sigatom() do
        t = time()
        while result[] === missing && time() - t < 10
            ccall((:g_main_context_iteration, GObjects.libglib), Cint, (Ptr{Cvoid}, Cint), C_NULL, true)
        end
    end
    @test result[] === nothing
end
@test GObjects.is_loop_running()

x = Ref{Int}(1)

function g_timeout_add_cb()
    x[] = 2
    false
end

g_idle_add(g_timeout_add_cb)
sleep(1.0)
@test x[] == 2

x[] = 1 #reset
g_timeout_add(g_timeout_add_cb, 1)
sleep(0.5)
@test x[] == 2

# do syntax

x[] = 1 #reset
g_idle_add() do
  x[] = 2
  return false # only call once
end
sleep(0.5)
@test x[] == 2

x[] = 1 #reset
g_timeout_add(1) do
  x[] = 2
  return false # only call once
end
sleep(0.5)
@test x[] == 2

# macro syntax

x[] = 1 #reset
@idle_add begin
  x[] = 2
end
sleep(0.5)
@test x[] == 2

# removing a source

x[] = 1 #reset
id = g_timeout_add(1) do
  x[] = 2
  return false # only call once
end
g_source_remove(id)
sleep(0.5)
@test x[] == 1

@test GObjects.get_uv_loop_integration() in ["auto","enabled","disabled"]

# pausing the loop

x[] = 1 # reset

GObjects.pause_main_loop() do
    @test GObjects.is_loop_running() == false
    x[] = 2
end

@test GObjects.is_loop_running() == true
@test x[] == 2

end

@testset "guarded" begin

unhandled = convert(Cint, false)

foo1 = @guarded (x,y) -> x+y
bar1 = @guarded (x,y) -> x+y+k
@guarded foo2(x,y) = x+y
@guarded bar2(x,y) = x+y+k
@guarded function foo3(x,y)
    x+y
end
@guarded function bar3(x,y)
    x+y+k
end
@guarded unhandled function bar4(x,y)
    x+y+k
end

@test foo1(3,5) == 8
@test @test_logs (:warn, "Error in @guarded callback") bar1(3,5) === nothing
@test foo2(3,5) == 8
@test @test_logs (:warn, "Error in @guarded callback") bar2(3,5) === nothing
@test foo3(3,5) == 8
@test @test_logs (:warn, "Error in @guarded callback") bar3(3,5) === nothing
@test @test_logs (:warn, "Error in @guarded callback") bar4(3,5) == unhandled

end

@testset "preferences" begin

GObjects.set_uv_loop_integration("auto")
check = GObjects.is_uv_loop_integration_enabled()

end
