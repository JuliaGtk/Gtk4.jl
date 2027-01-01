"""
    GListStore(t)

Create a GListStore, which is an array of GObjects that implements the
GListModel interface. The argument `t` can be a Julia type corresponding to a
GObject type (such as `GSimpleAction`) or a symbol (such as `:GSimpleAction`).
A symbol only works if the type has already been registered with GLib, which for
many types happens when they are first used.
"""
function GListStore(t)
    t = g_type_from_name(Symbol(t))
    t == 0 && error("Invalid GType")
    G_.ListStore_new(t)
end

function GListStore(::Type{T}) where T <: GObject
    # `g_type` returns the parent's GType for a subclass that was registered from Julia, so look
    # for a GType with the same name first.
    t = g_type_from_name(nameof(T))
    G_.ListStore_new(t == 0 ? g_type(T) : t)
end

push!(ls::GListStore, item) = (G_.append(ls, item); ls)
pushfirst!(ls::GListStore, item) = (G_.insert(ls, 0, item); ls)
function insert!(ls::GListStore, i::Integer, item)
    1 <= i <= length(ls) + 1 || throw(BoundsError(ls, i))
    G_.insert(ls, i-1, item)
    ls
end
empty!(ls::GListStore) = (G_.remove_all(ls); ls)
function deleteat!(ls::GListStore, i::Integer)
    1 <= i <= length(ls) || throw(BoundsError(ls, i))
    G_.remove(ls, i-1)
    ls
end

length(ls::GListStore) = length(GListModel(ls))
function getindex(ls::GListStore, i::Integer)
    1 <= i <= length(ls) || throw(BoundsError(ls, i))
    G_.get_item(GListModel(ls), i - 1)
end
iterate(ls::GListStore, i=0) = (i==length(ls) ? nothing : (getindex(ls, i+1),i+1))
eltype(::Type{<:GListStore}) = GObject
Base.keys(lm::GListStore) = Base.OneTo(length(lm))
Base.lastindex(lm::GListStore) = length(lm)

show(io::IO, ls::GListStore) = show(io, GListModel(ls), GListStore)

## GListModel interface
length(lm::GListModel) = G_.get_n_items(lm)
function getindex(lm::GListModel, i::Integer)
    1 <= i <= length(lm) || throw(BoundsError(lm, i))
    G_.get_item(lm, i - 1)
end
iterate(lm::GListModel, i=0) = (i==length(lm) ? nothing : (getindex(lm, i+1),i+1))
eltype(::Type{GListModel}) = GObject
Base.keys(lm::GListModel) = 1:length(lm)
Base.lastindex(lm::GListModel) = length(lm)

function _get_screenheight(io)
    if !(get(io, :limit, false)::Bool)
        return typemax(Int)
    else
        sz = displaysize(io)::Tuple{Int,Int}
        return sz[1] - 4
    end
end

function show(io::IO, lm::GListModel, t = GListModel)
    l=length(lm)
    if l>0
        screenheight = _get_screenheight(io)
        print(io, l)
        println(io, "-element $t:")
        if l<= screenheight
            for el in lm
                print(io," ")
                print(IOContext(io, :compact=>true), el)
                if el != last(lm)
                    println(io)
                end
            end
        else
            halfheight = div(screenheight,2)
            for i in 1:halfheight-1
                print(io," ")
                println(IOContext(io, :compact=>true), lm[i])
            end
            println(io," \u22ee")
            for i in l - halfheight+1:l
                print(io," ")
                print(IOContext(io, :compact=>true), lm[i])
                if i!=l
                    println(io)
                end
            end
        end
    else
        println(io, "0-element GListModel")
    end
end
