using Gtk4, Gtk4.GLib, Test

@testset "List view" begin
win = GtkWindow("Listview demo")
sw = GtkScrolledWindow()
push!(win, sw)

slist0 = GtkStringList()
@test length(slist0) == 0
show(IOBuffer(), slist0)
show(IOBuffer(), GListModel(slist0))

slist = GtkStringList(["Apple","Orange","Kiwi"])
show(IOBuffer(), slist)
show(IOContext(IOBuffer(),:limit=>true,:displaysize=>(5,80)),slist)
model = GLib.GListModel(slist)
show(IOBuffer(), model)
show(IOContext(IOBuffer(),:limit=>true,:displaysize=>(5,80)),model)
push!(slist, "Mango")

@test length(slist) == 4
@test slist[2]=="Orange"
@test slist[end]=="Mango"
@test collect(slist) isa Vector{String}
@test_throws BoundsError slist[0]
@test_throws BoundsError slist[5]
@test_throws BoundsError deleteat!(slist, 0)
@test_throws BoundsError deleteat!(slist, 5)
@test_throws BoundsError slist0[1]
@test length(slist) == 4

l = [s for s in model]
@test length(l) == 4

# properties whose type is an interface
dd = GtkDropDown()
@test dd.model === nothing
@test get_gtk_property(dd, :model, GListModel) === nothing
dd.model = slist
@test dd.model === slist
@test get_gtk_property(dd, :model, GListModel) isa GListModel
@test get_gtk_property(dd, :model, GListModel) == slist
@test GtkSingleSelection(GListModel(slist)).model === slist
GLib.propertyinfo(dd, :model)

# test GtkStringObject by indexing using GListModel's methods
so1 = GListModel(slist)[1]
@test string(so1) == "Apple"

function setup_cb(f, li)
    set_child(li,GtkLabel(""))
end

function bind_cb(f, li)
    text = li[].string
    label = get_child(li)
    label.label = text
end

factory = GtkSignalListItemFactory()
list = GtkListView(GtkSelectionModel(GtkSingleSelection(model)))
Gtk4.factory(list,factory)

signal_connect(setup_cb, factory, "setup")
signal_connect(bind_cb, factory, "bind")

sw[]=list
@test sw[] == list

deleteat!(slist, 1)
@test slist[1] == "Orange"
@test length(slist) == 3
empty!(slist)
@test length(slist) == 0

destroy(win)

end

@testset "Bitset" begin
bs=GtkBitset()
@test isempty(bs)
@test length(bs)==0
push!(bs, 3)
@test 3 in bs
@test !(4 in bs)
end

function match(item)
  label = item.child
  return startswith(label.label, "widget")
end

alpha_compare(item1, item2) = isless(item1.child.label, item2.child.label) ? -1 : 1

# extracting a value from a GValue does not leak a reference to the object it holds
@testset "references held by GValues" begin
refcount(x::GObject) = unsafe_load(Ptr{Cuint}(x.handle + sizeof(Ptr{Cvoid})))
function test_no_leak(f, x)
    @test f() === x
    GC.gc()
    n = refcount(x)
    for i = 1:100
        f()
    end
    GC.gc()
    @test refcount(x) <= n
end
slist = GtkStringList(["Apple","Orange"])
dd = GtkDropDown()
dd.model = slist
me = GtkPropertyExpression(GtkDropDown, "model")
test_no_leak(() -> Gtk4.evaluate(me, dd), slist)

label = GtkLabel("in a list store")
store = GtkListStore(GtkLabel)
push!(store, (label,))
storemodel = GtkTreeModel(store)
storeiter = Gtk4.iter_from_index(store, 1)
test_no_leak(() -> storemodel[storeiter, 1], label)

# "create-window" declares its argument as a GtkWidget
nb = GtkNotebook()
nb2 = GtkNotebook()
signal_connect((_, page) -> page === label ? nb2 : nothing, nb, "create-window")
test_no_leak(() -> signal_emit(nb, "create-window", GtkNotebook, label), nb2)
end

@testset "ListBox" begin
win = GtkWindow("ListBox demo with filter")
box = GtkBox(:v)
entry = GtkSearchEntry()
sw = GtkScrolledWindow()
push!(box, entry)
push!(box, sw)
push!(win, box)

listBox = GtkListBox()
l=GtkLabel("widget 1")
push!(listBox, l)
@test listBox[1].child == l
l0=GtkLabel("widget 0")
pushfirst!(listBox, l0)
@test listBox[1].child == l0
lmiddle=GtkLabel("widget 0.5")
insert!(listBox,2,lmiddle)
@test listBox[2].child == lmiddle

delete!(listBox, listBox[1])
@test listBox[2].child == l

listBox[1] = GtkLabel("widget 2")
@test listBox[2].child != l
sw[] = listBox
listBox.vexpand = true

Gtk4.set_filter_func(listBox, nothing)
Gtk4.set_sort_func(listBox, nothing)
Gtk4.set_sort_func(listBox, alpha_compare)

# while we're at it, test GtkExpression
pe = GtkPropertyExpression(GtkWindow, "title")
rgv=Ref(GLib.GValue())
Gtk4.G_.evaluate(pe, win, rgv)
#@test rgv[String] == "ListBox demo with filter"
#@test Gtk4.evaluate(pe, win) == "ListBox demo with filter"

ce = GtkConstantExpression(Gtk4.GLib.gvalue(3.0))
rgv[] = GLib.GValue()
Gtk4.G_.evaluate(ce, nothing, rgv)
@test rgv[Float64] == 3.0
@test Gtk4.evaluate(ce) == 3.0

destroy(win)

end

@testset "FlowBox" begin
win = GtkWindow("FlowBox demo with filter")
box = GtkBox(:v)
entry = GtkSearchEntry()
sw = GtkScrolledWindow()
push!(box, entry)
push!(box, sw)
push!(win, box)

listBox = GtkFlowBox()
l=GtkLabel("widget 1")
push!(listBox, l)
@test listBox[1].child == l
l0=GtkLabel("widget 0")
pushfirst!(listBox, l0)
@test listBox[1].child == l0
lmiddle=GtkLabel("widget 0.5")
insert!(listBox,2,lmiddle)
@test listBox[2].child == lmiddle

delete!(listBox, listBox[1])
@test listBox[2].child == l

listBox[1] = GtkLabel("widget 2")
@test listBox[2].child != l
sw[] = listBox
listBox.vexpand = true

Gtk4.set_filter_func(listBox, nothing)
Gtk4.set_sort_func(listBox, nothing)

Gtk4.set_filter_func(listBox, match)
Gtk4.set_sort_func(listBox, alpha_compare)

destroy(win)
end

@testset "GridView" begin
gridview = GtkGridView()
end

@testset "ColumnView" begin
columnview = GtkColumnView()
col = GtkColumnViewColumn("first column")
push!(columnview, col)
end

@testset "CustomFilter and CustomSorter" begin
filt = GtkCustomFilter(match)
Gtk4.set_filter_func(filt,nothing)
Gtk4.set_filter_func(filt,match)
Gtk4.changed(filt)

sorter = GtkCustomSorter(alpha_compare)
Gtk4.set_sort_func(sorter,nothing)
Gtk4.set_sort_func(sorter,alpha_compare)
Gtk4.changed(sorter)

end
