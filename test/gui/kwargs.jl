using Test, Gtk4, Gtk4.GLib

@testset "constructor keyword arguments" begin

@testset "GtkApplication" begin
    flags(app) = GLib.G_.get_flags(app)
    NONE = GLib.ApplicationFlags_FLAGS_NONE
    HANDLES_OPEN = GLib.ApplicationFlags_HANDLES_OPEN
    path = "/julia/gtk4"
    for app in (GtkApplication(; resource_base_path = path),
                GtkApplication("julia.gtk4.kwargs"; resource_base_path = path),
                GtkApplication("julia.gtk4.kwargs", NONE; resource_base_path = path))
        @test app.resource_base_path == path
        @test flags(app) == NONE
    end
    @test flags(GtkApplication("julia.gtk4.kwargs", HANDLES_OPEN)) == HANDLES_OPEN
    @test_throws MethodError GtkApplication(1)
    @test_throws MethodError GtkApplication(1, HANDLES_OPEN)
end

# all properties of these are inherited from a parent or an interface
@testset "inherited properties" begin
    s = GtkSeparator(:v; name = "separator")
    @test s.name == "separator"
    @test s.orientation == Gtk4.Orientation_VERTICAL
    @test GtkFixed(; name = "fixed").name == "fixed"
    @test GtkGestureClick(; button = 3).button == 3
end

end
