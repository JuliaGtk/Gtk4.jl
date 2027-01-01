push!(@nospecialize(w::GtkWidget), c::GtkEventController) = (G_.add_controller(w,c); w)
delete!(@nospecialize(w::GtkWidget), c::GtkEventController) = (G_.remove_controller(w,c); w)

@doc """
    widget(c::GtkEventController)

Returns the widget associated with an event controller.
""" widget

observe_controllers(@nospecialize(w::GtkWidget)) = GListModel(G_.observe_controllers(w))

"""
    find_controller(w::GtkWidget, ::Type{T}) where T <: GtkEventController

Returns an event controller of type T connected to a widget, or nothing if one
doesn't exist. This function is intended for testing purposes (to simulate
events) and is not recommended otherwise, as there is a performance
penalty for creating a list of a widget's event controllers.

Related GTK function: [`gtk_widget_observe_controllers`](https://docs.gtk.org/gtk4/method.Widget.observe_controllers.html))
"""
function find_controller(@nospecialize(w::GtkWidget), ::Type{T}) where T<: GtkEventController
    list = observe_controllers(w)
    i=findfirst(c->isa(c,T), list)
    i!==nothing ? list[i] : nothing
end

function GtkEventControllerMotion(@nospecialize(widget::GtkWidget))
    g = G_.EventControllerMotion_new()
    push!(widget, g)
    g
end
function GtkEventControllerScroll(flags,@nospecialize(widget::GtkWidget))
    g = G_.EventControllerScroll_new(flags)
    push!(widget, g)
    g
end
function GtkEventControllerKey(@nospecialize(widget::GtkWidget))
    g = G_.EventControllerKey_new()
    push!(widget, g)
    g
end
function GtkShortcutController(@nospecialize(widget::GtkWidget))
    g = G_.ShortcutController_new()
    push!(widget, g)
    g
end

"""
    add_action_shortcut(scc::GtkShortcutController,trigger::AbstractString,action::AbstractString)

Adds a shortcut specified by a string like "<Control>S" for an action (such as
"app.save") to a `GtkShortcutController`.
"""
function add_action_shortcut(scc::GtkShortcutController,trigger::AbstractString,action::AbstractString)
    t = GtkShortcutTrigger(trigger)
    t === nothing && error("unable to parse $trigger into a GtkShortcutTrigger")
    a = GtkShortcutAction("action($action)")
    a === nothing && error("unable to parse action($action) into a GtkShortcutAction")
    sc = GtkShortcut(t,a)
    Gtk4.G_.add_shortcut(scc,sc)
end

push!(sc::GtkShortcutController, s::GtkShortcut) = (G_.add_shortcut(sc,s);sc)

function GtkGestureClick(@nospecialize(widget::GtkWidget),button=1)
    g = G_.GestureClick_new()
    button != 1 && G_.set_button(g, button)
    push!(widget, g)
    g
end

function GtkGestureDrag(@nospecialize(widget::GtkWidget))
    g = G_.GestureDrag_new()
    push!(widget, g)
    g
end

function GtkGestureZoom(@nospecialize(widget::GtkWidget))
    g = G_.GestureZoom_new()
    push!(widget, g)
    g
end

function GtkEventControllerFocus(@nospecialize(widget::GtkWidget))
    g = G_.EventControllerFocus_new()
    push!(widget, g)
    g
end

function GtkDropTarget(t::Type, action = DragAction_COPY, widget = nothing)
    g = G_.DropTarget_new(GObjects.g_type(t), action)
    if widget !== nothing
        push!(widget,g)
    end
    g
end

function on_signal_destroy(@nospecialize(destroy_cb::Function), widget::GtkWidget, vargs...)
    signal_connect(destroy_cb, widget, "destroy", Cvoid, (), vargs...)
end

"""
    reveal(w::GtkWidget)

Triggers a redraw of a widget by calling GTK's `gtk_widget_queue_draw`.

Related GTK function: [`gtk_widget_queue_draw`()](https://docs.gtk.org/gtk4/method.Widget.queue_draw.html))
"""
reveal(@nospecialize(w::GtkWidget)) = G_.queue_draw(w)
