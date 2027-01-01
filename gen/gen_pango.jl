using GI
GI.prepend_search_path("/usr/lib64/girepository-1.0")

ns = GINamespace(:Pango,"1.0")
path="../Pango/src/gen"

GI.export_consts!(ns, path, "pango"; export_constants = false)

## structs

toplevel, exprs, exports = GI.output_exprs()

first_list=[:Language,:Color,:AttrClass,:Rectangle,:FontDescription,:Attribute,:Analysis,:Item,:GlyphGeometry,:GlyphInfo,:GlyphString,:GlyphItem]

struct_skiplist = []

# These contain bitfields, which are not described by the typelib, so they are defined by hand
bitfield_structs = [:GlyphVisAttr,:LogAttr,:LayoutLine]

GI.export_struct_exprs!(ns,path, "pango", bitfield_structs, []; first_list = first_list)

struct_method_skiplist=[:filter,:get_tabs]

# skips are to avoid method name collisions
object_method_skiplist=[:get_features]

GI.export_methods!(ns,path,"pango"; object_method_skiplist = object_method_skiplist, struct_skiplist = struct_skiplist, struct_method_skiplist = struct_method_skiplist)

# shape* fill in a glyph string that the caller has to create, and BidiType is not generated
skiplist=[:shape,:shape_full,:shape_item,:shape_with_flags,:bidi_type_for_unichar]

GI.export_functions!(ns,path,"pango"; skiplist = skiplist)

