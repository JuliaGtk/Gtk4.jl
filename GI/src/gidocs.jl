# extracting documentation strings from .gir XML files

read_gir(path::AbstractString) = read(path, XML.Node)

function read_gir(m::Module, ns::GINamespace)
    d = m.find_artifact_dir()*"/share/gir-1.0/$(GI.ns_id(ns)).gir"
    !isa(d,String) && error("Can't find GIR")
    read_gir(d)
end

# Elements named `t` that are direct children of a <namespace> element
function gir_items(d, t)
    items = XML.Node{String}[]
    for repository in XML.eachelement(d), ns in XML.eachelement(repository)
        XML.tag(ns) == "namespace" || continue
        append!(items, Iterators.filter(e -> XML.tag(e) == t, XML.eachelement(ns)))
    end
    items
end

function append_doc!(exprs, docstring, name)
    push!(exprs, Expr(:macrocall, Symbol("@doc"), nothing, docstring, name))
end

function doc_add_link(docstring, l)
    # FIXME: should escape the string in the square brackets because the underscores mess up the markdown formatting
    if docstring != ""
        dc = "$docstring\n \n"
    else
        dc = ""
    end
    dc*"See the [GTK docs]($l)."
end

_name_match(n, name)=n["name"]==String(name)

function doc_item(d, name, t)
    all_items=gir_items(d, t)
    n=findfirst(Base.Fix2(_name_match, name),all_items)
    if n !== nothing
        for e in XML.eachelement(all_items[n])
            if XML.tag(e) == "doc"
                content=XML.string_value(e)
                lines=split(content,"\n\n")
                if length(lines)>1
                    return lines[1] # just pull the first chunk: a brief summary
                else
                    return content
                end
            end
        end
    end
    return nothing
    end

for (item, xmlitem) in [
    (:const, "constant"), (:enum, "enumeration"), (:flags, "bitfield"),
    (:struc, "record"), (:object, "class")]
    @eval function $(Symbol("doc_$(item)"))(d, name)
        doc_item(d, name, $xmlitem)
    end
    @eval function $(Symbol("doc_$(item)_add_link"))(docstring, name, nsstring)
        doc_add_link(docstring, $(Symbol("gtkdoc_$(item)_url"))(nsstring, name))
    end
end

# Pulling the docstrings from the XML is disabled by default due to licensing concerns.

function append_const_docs!(exprs, ns, d, c; incl_text=false)
    for x in c
        dc = GI.doc_const(d,x)
        if dc !== nothing
            if !incl_text
                dc = ""
            end
            dc = GI.doc_const_add_link(dc, x, ns)
            GI.append_doc!(exprs, dc, x)
        end
    end
    for x in c
        dc = GI.doc_enum(d,x)
        if dc !== nothing
            if !incl_text
                dc = ""
            end
            dc = GI.doc_enum_add_link(dc, x, ns)
            GI.append_doc!(exprs, dc, x)
        end
    end
    for x in c
        dc = GI.doc_flags(d,x)
        if dc !== nothing
            if !incl_text
                dc = ""
            end
            dc = GI.doc_flags_add_link(dc, x, ns)
            GI.append_doc!(exprs, dc, x)
        end
    end
end

function append_struc_docs!(exprs, ns, d, c, gins; incl_text=false)
    for x in c
        dc = GI.doc_struc(d,x)
        if dc !== nothing
            if !incl_text
                dc = ""
            end
            dc = GI.doc_struc_add_link(dc, x, ns)
            GI.append_doc!(exprs, dc, get_full_name(gins[x]))
        end
    end
end

function append_object_docs!(exprs, ns, d, c, gins; incl_text=false, skiplist=[])
    for x in c
        if x in skiplist
            continue
        end
        dc = GI.doc_object(d,x)
        if dc !== nothing
            if !incl_text
                dc = ""
            end
            dc = GI.doc_object_add_link(dc, x, ns)
            GI.append_doc!(exprs, dc, get_full_name(gins[x]))
        end
    end
end
