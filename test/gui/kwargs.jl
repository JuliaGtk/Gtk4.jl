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

@testset "GtkWindow" begin
    w = GtkWindow("title", 300, 200; name = "window", modal = true)
    @test w.title == "title"
    @test w.name == "window"
    @test w.modal
    @test w.visible
    destroy(w)

    w = GtkWindow("title"; visible = false)
    @test !w.visible
    destroy(w)
    w = GtkWindow("title", -1, -1, true, false; name = "window")
    @test !w.visible
    destroy(w)

    label = GtkLabel("label")
    w = GtkWindow(label; title = "title")
    @test w[] === label
    @test w.title == "title"
    @test w.visible
    destroy(w)
    w = GtkWindow(GtkLabel("label"); visible = false)
    @test !w.visible
    destroy(w)
    w = GtkWindow(GtkLabel("label"), "title"; name = "window")
    @test w.title == "title"
    @test w.name == "window"
    destroy(w)
end

@testset "buttons and menus" begin
    label = GtkLabel("label")
    b = GtkButton(label; name = "button")
    @test b[] === label
    @test b.name == "button"
    for s in (:label, :mnemonic, :icon_name)
        @test GtkButton(s, "text"; name = "button").name == "button"
    end
    for with_entry in (true, false)
        cb = GtkComboBoxText(with_entry; name = "combo")
        @test cb.name == "combo"
        @test cb.has_entry == with_entry
    end
    menu = GMenu()
    @test GtkPopoverMenu(menu; name = "menu").name == "menu"
    for (nested, flags) in ((false, Gtk4.PopoverMenuFlags_SLIDING), (true, Gtk4.PopoverMenuFlags_NESTED))
        p = GtkPopoverMenu(menu, nested; name = "menu")
        @test p.name == "menu"
        @test Gtk4.G_.get_flags(p) == flags
    end
    @test GtkPopoverMenuBar(menu; name = "menu").name == "menu"
end

end
