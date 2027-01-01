using GI
GI.prepend_search_path("/usr/lib64/girepository-1.0")
# Directory containing the GTK .gir and .typelib files; see README.md.
gtk_prefix = get(ENV, "GTK_PREFIX", "/usr")
GI.prepend_search_path("$gtk_prefix/lib64/girepository-1.0")

# GTK has a different enum with the same name
GI.enum_type_names[(:Pango,:WrapMode)] = :(Pango.WrapMode)

path="../src/gen"

ns = GINamespace(:Gtk,"4.0")
d = GI.read_gir("$gtk_prefix/share/gir-1.0/$(GI.ns_id(ns)).gir")

GI.export_consts!(ns, path, "gtk4", []; doc_xml = d, exclude_deprecated = false)

disguised = Symbol[]
struct_skiplist=vcat(disguised, [:PageRange,:TreeRowReference])
constructor_skiplist=[:new_first]

object_skiplist=[:CClosureExpression,:ClosureExpression,:ParamSpecExpression,:PrintUnixDialog,:PageSetupUnixDialog]
obj_constructor_skiplist=[:new_from_resource,:new_with_mnemonic,:new_with_text,:new_with_entry,:new_with_model_and_entry,:new_for_resource,:new_from_icon_name]

GI.export_struct_exprs!(ns,path, "gtk4", struct_skiplist, [:BitsetIter,:BuildableParser]; doc_xml = d, object_skiplist = object_skiplist, constructor_skiplist = constructor_skiplist, output_boxed_cache_init = false, output_boxed_types_def = false, output_object_cache_define = false, output_object_cache_init = false, object_constructor_skiplist = obj_constructor_skiplist, doc_skiplist = [:Builder, :Notebook, :Grid, :Stack, :StackSwitcher, :SpinButton, :StackSidebar, :Image, :Picture, :ProgressBar, :Spinner, :CheckButton, :ToggleButton], exclude_deprecated = false)

## object methods
skiplist=[:create_closure,:activate_cell,:event,:start_editing,:filter_keypress,:append_node,:im_context_filter_keypress,:get_backlog,:get,:get_default,:get_for_display,:get_current_event_state,:get_axes,:push_component_transfer]

object_skiplist=vcat(object_skiplist,[:CellArea,:CellRenderer,:MnemonicAction,:NeverTrigger,:NothingAction,:PrintJob,:PrintSettings,:RecentManager])

# methods of GActionMap that are skipped in gen_gio.jl
interface_helper_skiplist=[:add_action_entries,:remove_action_entries]

GI.export_methods!(ns,path,"gtk4"; exclude_deprecated = false, interface_helper_skiplist = interface_helper_skiplist, object_method_skiplist = skiplist, object_skiplist = object_skiplist, interface_method_skiplist = [:start_editing, :install_properties], interface_skiplist = [:PrintOperationPreview], struct_skiplist = vcat(struct_skiplist,[:BitsetIter,:BuildableParseContext,:CssSection]))

skiplist=[:editable_install_properties,:ordering_from_cmpfunc,:value_set_expression,:value_take_expression]

GI.export_functions!(ns,path,"gtk4"; skiplist = skiplist, exclude_deprecated=false)
