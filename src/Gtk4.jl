module Gtk4

import Base: unsafe_convert, length, size, parent, push!, pushfirst!, insert!,
             pop!, show, length, setindex!, getindex, iterate, eltype, IteratorSize,
             convert, empty!, string, popfirst!, size, delete!, in, close, stack,
             deleteat!, splice!, first, parent, (:), getproperty, setproperty!, copy,
             minimum, maximum

import CEnum: @cenum
import BitFlags: @bitflag
import ColorTypes
import ColorTypes: Colorant, RGBA, red, green, blue, alpha
import FixedPointNumbers: N0f8, N0f16
using GObjects
using GObjects: _GSList, _GTypeClass, _GTypeInterface, _GValue, bytestring, check_err,
    convert_if_not_null, err_buf, GBoxed, GError, GInitiallyUnowned, glist_iter,
    GListStoreLeaf, gobject_ref, GParam, gtkdoc_method_url, gtkdoc_struc_url, GType,
    GTypeInstance, GValue, GValueLike, Maybe, string_or_nothing
import GObjects as GLib
export GLib
using GdkPixbufs
import GdkPixbufs as GdkPixbufLib
using Pango

# Generated code in this package (and the Graphene module bundled below) cannot
# register its GType/signal metadata straight into GObjects' own registries:
# see the comment on `GObjects._g_type_providers` for why. Instead it's
# recorded in this package's own registries -- an ordinary, safe, same-package
# mutation -- and handed to GObjects as a single provider registration from
# `__init__`.
const _leaf_g_types = Dict{Type,Any}()
const _signal_names = Dict{Type,Vector{Symbol}}()
const _signal_types = Dict{Type,Dict{Symbol,Tuple{Any,Any}}}()

register_g_type!(T, f) = (_leaf_g_types[T::Type] = f; nothing)
register_signals!(T, names::Vector{Symbol}) = (_signal_names[T::Type] = names; nothing)
register_signal_types!(T, d::Dict{Symbol,Tuple{Any,Any}}) = (_signal_types[T::Type] = d; nothing)

include("Graphene.jl")

@static if GObjects.libdir == ""
    using GTK4_jll, Glib_jll
    using Xorg_xkeyboard_config_jll, adwaita_icon_theme_jll, hicolor_icon_theme_jll
else
    const libgtk4 = joinpath(GObjects.libdir, "libgtk-4.so")
end

using ..Graphene

using Dates
using Preferences: Preferences, @load_preference, @set_preferences!

using Reexport
@reexport using Graphics
import .Graphics: width, height, getgc, scale, center, clip
import Cairo: destroy, text, status

include("gen/gdk4_consts")
include("gen/gdk4_structs")
include("gen/gsk4_consts")
include("gen/gsk4_structs")
include("gen/gtk4_consts")
include("gen/gtk4_structs")

const ModifierType_NONE = ModifierType_NO_MODIFIER_MASK

# Signal handlers receive modifiers as a `ModifierType`. These methods let them use the integer
# constant `MODIFIER_MASK`, as in `ModifierType(state & MODIFIER_MASK)`.
ModifierType(x::ModifierType) = x
Base.:&(x::ModifierType, mask::Integer) = Integer(x) & mask
Base.:&(mask::Integer, x::ModifierType) = mask & Integer(x)

module G_

using GObjects
using GObjects: libglib, libgobject, libgio
using GObjects: _GString, _GValue, bytestring, check_err, convert_if_not_null, err_buf,
    GAsyncReadyCallback, GError, GHashTable, GParam, GStringLike, GType, GValue,
    GValueLike, length_zt, Maybe, nothing_to_null, string_or_nothing
const GLib = GObjects
using Pango
using Pango.Cairo
using ..Graphene
using GdkPixbufs
using ..Gtk4

using GTK4_jll

using ..Gtk4: BlendMode, Corner, FillRule, GLUniformType, LineCap, LineJoin, MaskMode, PathDirection, PathOperation, RenderNodeType, ScalingFilter, SerializationError, TransformCategory, PathForeachFlags, AxisUse, CrossingMode, DevicePadFeature, DeviceToolType, DmabufError, DragCancelReason, EventType, FullscreenMode, GLError, Gravity, InputSource, KeyMatch, MemoryFormat, NotifyType, ScrollDirection, ScrollUnit, SubpixelLayout, SurfaceEdge, TextureError, TitlebarGesture, TouchpadGesturePhase, VulkanError, AnchorHints, AxisFlags, DragAction, FrameClockPhase, GLAPI, ModifierType, PaintableFlags, SeatCapabilities, ToplevelState, AccessibleAnnouncementPriority, AccessibleAutocomplete, AccessibleInvalidState, AccessiblePlatformState, AccessibleProperty, AccessibleRelation, AccessibleRole, AccessibleSort, AccessibleState, AccessibleTextContentChange, AccessibleTextGranularity, AccessibleTristate, Align, ArrowType, AssistantPageType, BaselinePosition, BorderStyle, BuilderError, ButtonsType, CellRendererAccelMode, CellRendererMode, Collation, ConstraintAttribute, ConstraintRelation, ConstraintStrength, ConstraintVflParserError, ContentFit, CornerType, CssParserError, CssParserWarning, DeleteType, DialogError, DirectionType, EditableProperties, EntryIconPosition, EventSequenceState, FileChooserAction, FileChooserError, FilterChange, FilterMatch, FontLevel, GraphicsOffloadEnabled, IconSize, IconThemeError, IconViewDropPosition, ImageType, InputPurpose, InscriptionOverflow, Justification, LevelBarMode, License, ListTabBehavior, MessageType, MovementStep, NaturalWrapMode, NotebookTab, NumberUpLayout, Ordering, Orientation, Overflow, PackType, PadActionType, PageOrientation, PageSet, PanDirection, PolicyType, PositionType, PrintDuplex, PrintError, PrintOperationAction, PrintOperationResult, PrintPages, PrintQuality, PrintStatus, PropagationLimit, PropagationPhase, RecentManagerError, ResponseType, RevealerTransitionType, ScrollStep, ScrollType, ScrollablePolicy, SelectionMode, SensitivityType, ShortcutScope, ShortcutType, SizeGroupMode, SizeRequestMode, SortType, SorterChange, SorterOrder, SpinButtonUpdatePolicy, SpinType, StackTransitionType, StringFilterMatchMode, SymbolicColor, SystemSetting, TextDirection, TextExtendSelection, TextViewLayer, TextWindowType, TreeViewColumnSizing, TreeViewDropPosition, TreeViewGridLines, Unit, WrapMode, ApplicationInhibitFlags, BuilderClosureFlags, CellRendererState, DebugFlags, DialogFlags, EventControllerScrollFlags, FontChooserLevel, IconLookupFlags, InputHints, ListScrollFlags, PickFlags, PopoverMenuFlags, PrintCapabilities, ShortcutActionFlags, StateFlags, StyleContextPrintFlags, TextSearchFlags

include("gen/gdk4_methods")
include("gen/gdk4_functions")
include("gen/gsk4_methods")
include("gen/gsk4_functions")
include("gen/gtk4_methods")
include("gen/gtk4_functions")

function get_current_event_state(instance::GtkEventController)
    ret = ccall(("gtk_event_controller_get_current_event_state", libgtk4), UInt32, (Ptr{GObject},), instance)
    ret2 = ModifierType(ret & Gtk4.MODIFIER_MASK) # there are private values and according to the docs, we are supposed to mask them out
    ret2
end

end

import GObjects: activate,
              signal_handler_is_connected, signalnames,
              GListModel, start_main_loop, stop_main_loop,
              _GObjectClass, g_type_from_name

"""
    get_gtk_property(w::GObject, name)
    get_gtk_property(w::GObject, name, ::Type{T})

Another name for [`GLib.get_gobject_property`](@ref), for compatibility with Gtk.jl.
"""
const get_gtk_property = GLib.get_gobject_property

"""
    set_gtk_property!(w::GObject, name, value)
    set_gtk_property!(w::GObject, name, ::Type{T}, value)

Another name for [`GLib.set_gobject_property!`](@ref), for compatibility with Gtk.jl.
"""
const set_gtk_property! = GLib.set_gobject_property!

"""
    gtk_propertynames(w::GObject)

Another name for [`GLib.gobject_property_names`](@ref), for compatibility with Gtk.jl.
"""
const gtk_propertynames = GLib.gobject_property_names

# define accessor methods in Gtk4

let skiplist = [:selected_rows, :selected, :selection_bounds, # handwritten methods from Gtk.jl are probably better
            :filter, :string, :first, :error] # conflicts with Base exports
    for func in filter(x->startswith(string(x),"get_"),Base.names(G_,all=true))
        ms=methods(getfield(Gtk4.G_,func))
        v=Symbol(string(func)[5:end])
        v in skiplist && continue
        for m in ms
            GObjects.isgetter(m) || continue
            eval(GObjects.gen_getter(func,v,m))
        end
    end

    for func in filter(x->startswith(string(x),"set_"),Base.names(G_,all=true))
        ms=methods(getfield(Gtk4.G_,func))
        v=Symbol(string(func)[5:end])
        v in skiplist && continue
        for m in ms
            GObjects.issetter(m) || continue
            eval(GObjects.gen_setter(func,v,m))
        end
    end
end

let havechild = [:GtkButton,:GtkCheckButton,:GtkMenuButton,:GtkFrame,:GtkAspectFrame,
                 :GtkExpander,:GtkOverlay,:GtkPopover,:GtkRevealer,:GtkViewport,
                 :GtkSearchBar,:GtkComboBox,:GtkWindow,:GtkScrolledWindow]
    for haschild in havechild
        @eval begin
            getindex(w::$haschild) = G_.get_child(w)
            setindex!(w::$haschild, @nospecialize(c::Union{Nothing,GtkWidget})) = G_.set_child(w,c)
        end
    end
end

include("Gdk4.jl")
include("Gsk4.jl")
include("base.jl")
include("builder.jl")
include("input.jl")
include("windows.jl")
include("layout.jl")
include("buttons.jl")
include("displays.jl")
include("events.jl")
include("cairo.jl")
include("gl_area.jl")
include("lists.jl")
include("text.jl")
include("tree.jl")
include("deprecated.jl")
include("basic_exports.jl")

const lib_version = VersionNumber(
    G_.get_major_version(),
    G_.get_minor_version(),
    G_.get_micro_version())

function set_EGL_vendorlib_dirs(dirs)
    @set_preferences!("EGL_vendorlib_dirs" => dirs)
    @info("Setting will take effect after restarting Julia.")
end

# widget types defined outside this module
GLib.is_thread_bound(::GtkWidget) = true

const initialized = Ref(false)  # whether `init_check` succeeded, not necessarily the same as GTK4's `is_initialized`

function __init__()
    GLib.register_g_type_provider!(_leaf_g_types)
    GLib.register_signal_provider!(_signal_names, _signal_types)

    in("Gtk",[x.name for x in keys(Base.loaded_modules)]) && error("Gtk4 is incompatible with Gtk.")

    if VERSION >= v"1.11" && VERSION < v"1.13" && isinteractive()
        if (Threads.nthreads(:default) > 1 && Threads.nthreads(:interactive) == 0) ||
           Threads.nthreads(:interactive) > 1
            @warn("Gtk4 may freeze the REPL if there is more than one thread in its thread pool. Please set JULIA_NUM_THREADS to N,1 (for N default threads) and restart Julia.")
        end
    end

    # check that GTK is compatible with what the GI generated code expects
    vercheck = G_.check_version(MAJOR_VERSION,MINOR_VERSION,0)
    if vercheck !== nothing
        @warn "Gtk4 version check failed: $vercheck"
    end

    @static if GObjects.libdir == ""
        # Set XDG_DATA_DIRS so that Gtk can find its icons and schemas
        ENV["XDG_DATA_DIRS"] = join(filter(x -> x !== nothing, [
            dirname(adwaita_icons_dir),
            dirname(hicolor_icons_dir),
            joinpath(dirname(GTK4_jll.libgtk4_path::String), "..", "share"),
             Base.get(ENV, "XDG_DATA_DIRS", nothing)::Union{String,Nothing},
            ]), Sys.iswindows() ? ";" : ":")

        if !Sys.iswindows()
            # Help GTK find modules for printing, media, and input backends
            # May have consequences for GTK3 programs spawned by Julia
            ENV["GTK_PATH"] = joinpath(dirname(GTK4_jll.libgtk4_path::String),"gtk-4.0")
        
            # Following also works for finding the printing backends (and also may affect GTK3 programs)
            #ENV["GTK_EXE_PREFIX"] = GTK4_jll.artifact_dir
        end
    end

    gtype_wrapper_cache_init()
    gboxed_cache_init()

    @static if GObjects.libdir == ""
        if Sys.islinux() || Sys.isfreebsd()
            # Needed by xkbcommon:
            # https://xkbcommon.org/doc/current/group__include-path.html.  Related
            # to issue https://github.com/JuliaGraphics/Gtk.jl/issues/469
            ENV["XKB_CONFIG_ROOT"] = joinpath(Xorg_xkeyboard_config_jll.artifact_dir::String,
                                              "share", "X11", "xkb")

            # Tell libglvnd where to find libEGL
            d = @load_preference("EGL_vendorlib_dirs", "")
            if d != ""
                ENV["__EGL_VENDOR_LIBRARY_DIRS"] = d
            end
        end
    end

    # GTK objects must be destroyed on the thread that initializes GTK
    GLib.bind_release_thread(Gtk4)
    initialized[] = ccall((:gtk_init_check, libgtk4), Cint, ()) != 0
    if !initialized[]
        @warn("Gtk4 initialization failed. Calling Gtk4 methods will cause Julia to crash.")
        return
    end

    if Sys.islinux() || Sys.isfreebsd()
        G_.set_default_icon_name("julia")
    end

    # prevents warnings from being thrown when using file dialogs
    GObjects.G_.set_application_name("julia")
    GObjects.G_.set_prgname("julia")

    isinteractive() && GObjects.start_main_loop()
end

isinitialized() = G_.is_initialized()

include("precompiles.jl")
_precompile_()

end
