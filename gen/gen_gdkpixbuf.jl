using GI
GI.prepend_search_path("/usr/lib64/girepository-1.0")

printstyled("Generating code for GdkPixbuf\n";bold=true)

ns = GINamespace(:GdkPixbuf,"2.0")
d = GI.read_gir("/usr/share/gir-1.0/$(GI.ns_id(ns)).gir")
path="../GdkPixbufs/src/gen"

GI.export_consts!(ns, path, "gdkpixbuf", []; doc_prefix = "gdk-pixbuf", doc_xml = d, export_constants = false)

## structs

disguised = GI.read_disguised(d)
struct_skiplist=vcat(disguised,[:PixbufModule])

first_list=[:PixbufModulePattern]

# new_from_data doesn't keep the data alive: GdkPixbufs has its own constructor for arrays
obj_constructor_skiplist=[:new_from_resource,:new_with_mime_type,:new_from_resource_at_scale,:new_from_data]

# callbacks used only by new_from_data and save_to_callbackv
callback_skiplist=[:PixbufDestroyNotify,:PixbufSaveFunc]

struct_skiplist = GI.export_struct_exprs!(ns,path, "gdkpixbuf", struct_skiplist, []; doc_xml = d, object_constructor_skiplist = obj_constructor_skiplist, interface_skiplist = [:XdpProxyResolverIface], first_list = first_list, callback_skiplist = callback_skiplist, doc_prefix = "gdk-pixbuf")

# read_pixels returns a pointer without a length, and the callback of save_to_callbackv takes an array,
# which the generator doesn't support
object_method_skiplist=[:get_iter,:advance,:get_file_info_finish,:new_from_stream_async,:new_from_data,
                        :read_pixels,:save_to_callbackv]

# The interface helpers would call methods for GIcon and GLoadableIcon that don't exist in GdkPixbufs.G_.
GI.export_methods!(ns,path,"gdkpixbuf"; object_method_skiplist = object_method_skiplist, struct_skiplist = struct_skiplist, interface_helpers = false)
GI.export_functions!(ns,path,"gdkpixbuf")
