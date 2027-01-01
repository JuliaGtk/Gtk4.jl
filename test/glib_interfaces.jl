using Test, Gtk4, Gtk4.GLib, ColorTypes, FixedPointNumbers

# Methods in Gtk4.G_ for GDK and GTK objects that implement interfaces from GLib

@testset "GListModel" begin
    model = GtkStringList(["a", "b"])
    selection = GtkSingleSelection(GListModel(model))
    for m in (model, selection)
        @test Gtk4.G_.get_n_items(m) == 2
        @test Gtk4.G_.get_string(Gtk4.G_.get_item(m, 1)) == "b"
        @test Gtk4.G_.get_item(m, 2) === nothing
    end
end

@testset "GIcon" begin
    a = GdkMemoryTexture(fill(RGB{N0f8}(1, 0, 0), 4, 4))
    b = GdkMemoryTexture(fill(RGB{N0f8}(0, 0, 1), 4, 4))
    @test Gtk4.G_.equal(a, GIcon(a))
    @test !Gtk4.G_.equal(a, GIcon(b))
    @test Gtk4.G_.hash(a) == GLib.G_.hash(GIcon(a))
end

@testset "GActionMap and GActionGroup" begin
    app = GtkApplication("julia.gtk4.interfaces", GLib.ApplicationFlags_NON_UNIQUE)
    GLib.register(app)
    window = GtkApplicationWindow(app)
    action = GSimpleAction("test")
    Gtk4.G_.add_action(window, GAction(action))
    @test Gtk4.G_.has_action(window, "test")
    @test Gtk4.G_.list_actions(window) == ["test"]
    @test Gtk4.G_.get_action_enabled(window, "test")
    Gtk4.G_.remove_action(window, "test")
    @test !Gtk4.G_.has_action(window, "test")
    destroy(window)
end
