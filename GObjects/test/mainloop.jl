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

@testset "starting and stopping the main loop" begin

function loop_works()
    called = Ref(false)
    g_idle_add() do
        called[] = true
        false
    end
    timedwait(() -> called[], 5.0) === :ok
end

GObjects.stop_main_loop(true)
@test !GObjects.is_loop_running()
@test GObjects.stop_main_loop(true) === nothing

# starting twice before the task first runs starts a single task
task = GObjects.start_main_loop()
@test GObjects.start_main_loop() === task
@test GObjects.start_main_loop(true) === task
@test GObjects.is_loop_running()

# starting cancels a stop that has not taken effect
GObjects.stop_main_loop()
@test GObjects.start_main_loop(true) === task
sleep(0.1)
@test !istaskdone(task)
@test loop_works()

# stopping before the task first runs
GObjects.stop_main_loop(true)
task = GObjects.start_main_loop()
GObjects.stop_main_loop(true)
@test istaskdone(task)
@test !GObjects.is_loop_running()

# pausing a loop that is not running does not start it
@test GObjects.pause_main_loop(() -> 1) == 1
@test !GObjects.is_loop_running()

GObjects.start_main_loop(true)
@test GObjects.pause_main_loop(() -> 1) == 1
@test loop_works()

end

@testset "GApplication constructor" begin
    flags(app) = GObjects.G_.get_flags(app)
    NON_UNIQUE = GObjects.ApplicationFlags_NON_UNIQUE
    HANDLES_OPEN = GObjects.ApplicationFlags_HANDLES_OPEN
    @test flags(GApplication()) == GObjects.ApplicationFlags_FLAGS_NONE
    @test flags(GApplication("julia.gobjects.flags")) == GObjects.ApplicationFlags_FLAGS_NONE
    app = GApplication("julia.gobjects.flags", NON_UNIQUE | HANDLES_OPEN)
    @test flags(app) == NON_UNIQUE | HANDLES_OPEN
    @test GObjects.G_.get_application_id(app) == "julia.gobjects.flags"

    path = "/julia/gobjects"
    for app in (GApplication(; resource_base_path = path),
                GApplication("julia.gobjects.kwargs"; resource_base_path = path),
                GApplication("julia.gobjects.kwargs", HANDLES_OPEN; resource_base_path = path))
        @test app.resource_base_path == path
    end
    @test_throws MethodError GApplication(1)
end

@testset "main loop run by an application" begin

function run_app(before)
    app = GObjects.GApplication("julia.gobjects.test$(getpid())")
    results = Dict{Symbol,Any}()
    signal_connect(app, "activate") do _
        ccall((:g_application_hold, GObjects.libgio), Cvoid, (Ptr{GObject},), app)
        results[:running_in_activate] = GObjects.is_loop_running()
        results[:start_in_activate] = GObjects.start_main_loop(true)
        g_timeout_add(10) do
            results[:running] = GObjects.is_loop_running()
            results[:start] = GObjects.start_main_loop(true)
            GObjects.stop_main_loop(true)  # has no effect
            results[:paused] = @test_logs (:warn,) GObjects.pause_main_loop(() -> 1)
            ccall((:g_application_release, GObjects.libgio), Cvoid, (Ptr{GObject},), app)
            false
        end
        nothing
    end
    before()
    run(app)
    results
end

expected = Dict(:running_in_activate => true, :start_in_activate => nothing,
                :running => true, :start => nothing, :paused => 1)

GObjects.stop_main_loop(true)
@test run_app(() -> nothing) == expected
@test !GObjects.is_loop_running()

# a loop that is being stopped, or has not yet begun to run, does not compete with the application
GObjects.start_main_loop(true)
@test @test_logs(run_app(GObjects.stop_main_loop)) == expected
@test @test_logs((:warn,), run_app(GObjects.start_main_loop)) == expected
@test !GObjects.is_loop_running()

GObjects.start_main_loop(true)
@test GObjects.is_loop_running()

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

# Without the exit hook a process that is running the loop usually, but not always, hangs.
@testset "exit while the main loop is running" begin

function exits(code)
    script = "using GObjects; GObjects.start_main_loop(true); $code"
    p = run(pipeline(`$(Base.julia_cmd()) --startup-file=no --project=$(Base.active_project()) -e $script`; stderr = devnull); wait = false)
    done = timedwait(() -> process_exited(p), 60.0) === :ok
    done || kill(p, Base.SIGKILL)
    done && p.exitcode == 3
end

@test all(fetch.([@async(exits("exit(3)")) for i = 1:3]))
@test exits("g_idle_add(() -> exit(3)); sleep(30)")

end
