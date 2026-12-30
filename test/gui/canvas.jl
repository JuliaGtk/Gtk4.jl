using Test, Gtk4, Cairo

@testset "Canvas, AspectFrame, and event controllers" begin
c = GtkCanvas(100,100)
f = GtkAspectFrame(0.5, 1, 0.5, false)
f[] = c
@test f[] == c
gm = GtkEventControllerMotion(c)
gs = GtkEventControllerScroll(Gtk4.EventControllerScrollFlags_VERTICAL,c)
gk = GtkEventControllerKey(c)
ggc = GtkGestureClick(c)
ggd = GtkGestureDrag(c)
    gsc = GtkShortcutController(c)
    Gtk4.add_action_shortcut(gsc,"<Control>S","win.copy")
ggz = GtkGestureZoom(c)
t = Gtk4.find_controller(c,GtkEventControllerMotion)
@test t==gm
@test widget(gm) == c

# flags are passed to signal handlers as the flag type
state = Ref{Any}(nothing)
id = signal_connect(gk, "key-pressed") do controller, keyval, keycode, st
    state[] = st
    true
end
mods = Gtk4.ModifierType_CONTROL_MASK | Gtk4.ModifierType_SHIFT_MASK
@test signal_emit(gk, "key-pressed", Bool, UInt32('w'), UInt32(0), mods)
@test state[] === mods
@test Gtk4.ModifierType_CONTROL_MASK in state[]
@test Gtk4.ModifierType(state[] & Gtk4.MODIFIER_MASK) === mods
@test state[] & 4 == 4
@test 2 & state[] == 0
signal_handler_disconnect(gk, id)

function key_pressed_cb(::Ptr, keyval, keycode, st, user_data)
    user_data[] = st
    Cint(1)
end
state = Ref{Any}(nothing)
id = Gtk4.on_key_pressed(key_pressed_cb, gk, state)
@test signal_emit(gk, "key-pressed", Bool, UInt32('w'), UInt32(0), mods)
@test state[] === mods
# a combination of flags that includes a bit with no name
@test signal_emit(gk, "key-pressed", Bool, UInt32('w'), UInt32(0), reinterpret(Gtk4.ModifierType, 0x40000004))
@test Integer(state[]) == 0x40000004
signal_handler_disconnect(gk, id)

# every registered enum and flags type can be found from its GType
enumtypes = [T for d in GLib._g_type_providers for T in keys(d) if T <: Union{GLib.BitFlag,GLib.CEnum.Cenum}]
@test Gtk4.ModifierType in enumtypes
@test Gtk4.Align in enumtypes
@test Gtk4.Pango.Cairo.LineCap in enumtypes
@test all(T -> GLib._enum_type(GLib.g_type(T)) === T, enumtypes)

# signal types defined in Gtk4 can be looked up
@test GLib.signal_argument_types(GtkGesture, :begin) == (Gtk4.GdkEventSequence,)
@test GLib.signal_argument_types(GtkEventControllerKey, :key_pressed) == (UInt32, UInt32, Gtk4.ModifierType)
@test GLib.signal_argument_types(GtkWidget, :move_focus) == (Gtk4.DirectionType,)
@test GLib.signal_return_type(GtkEventControllerKey, :key_pressed) == Cint
@test all(Gtk4._signal_types) do (T, signals)
    all(name -> GLib.signal_return_type(T, name) isa Type &&
                all(t -> t isa Type, GLib.signal_argument_types(T, name)), keys(signals))
end

delete!(c, gk)
t = Gtk4.find_controller(c,GtkEventControllerKey)
@test t===nothing

drew = Ref(false)
resized = Ref(false)
c.draw = function(_)
    if isdefined(c,:back)
        ctx = Gtk4.getgc(c)
        set_source_rgb(ctx, 1.0, 0.0, 0.0)
        paint(ctx)
        drew[] = true
    end
end
gf = GtkEventControllerFocus(c)
w = GtkWindow(f, "Canvas")
draw(c)
sleep(0.5)
# tests below disabled because of issue in 1.11
#@test drew[]
drew[]=false
resize(c) do _
    resized[] = true
end
Gtk4.G_.set_content_width(c,200)
sleep(0.1)
#@test resized[]
#@test drew[]
reveal(c)
destroy(w)
end

@testset "SetCoordinates" begin
    cnvs = GtkCanvas(300, 280)
    sleep(0.2)
    draw(cnvs) do c
        set_coordinates(getgc(c), BoundingBox(0, 1, 0, 1))
    end
    win = GtkWindow(cnvs)
    sleep(1.0)
    s = size(cnvs)
    @test s[1] == 300
    @test s[2] == 280
    mtrx = Cairo.get_matrix(getgc(cnvs))
    @test mtrx.xx == 300
    @test mtrx.yy == 280
    @test mtrx.xy == mtrx.yx == mtrx.x0 == mtrx.y0 == 0
    surf = Gtk4.cairo_surface(cnvs)
    destroy(win)
end

@testset "Initially Hidden Canvas" begin
nb = GtkNotebook()
@test hasparent(nb)==false
vbox = GtkBox(:v)
c = GtkCanvas()
cursor(c,"crosshair")
push!(nb, vbox, "A")
push!(nb, c, "B")
insert!(nb, 2, GtkLabel("Something in the middle"), "A*")
pushfirst!(nb, GtkLabel("Something at the beginning"), "First")
splice!(nb, 3)
w = GtkWindow(nb,"TestDataViewer",600,600)
@test w[] == nb
@test parent(nb) == w
@test pagenumber(nb,c)==3
destroy(w)
end

@testset "Canvas initialization" begin
# must provide a nonzero size to use `init_back`
@test_throws ErrorException c = GtkCanvas(0,0,true)
c = GtkCanvas(10,10,true)
@test isdefined(c,:back)
end

