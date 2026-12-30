# Gtk4.jl

*Julia Bindings for Gtk version 4.x.*

## Introduction

Gtk4.jl is a Julia package providing bindings for the Gtk library: [https://www.gtk.org/](https://www.gtk.org/)

Complete Gtk documentation is available at [https://www.gtk.org/docs/](https://www.gtk.org/docs/)

The underlying GLib, GObject, and Gio libraries are wrapped by a separate package, GObjects, which is installed with Gtk4.jl and available as `Gtk4.GLib`. It can also be [used without Gtk4](howto/gobjects.md).

## Usage

  * Manual/tutorial: see [Getting Started](@ref) and following pages for an introduction to using the package, adapted from the [Gtk.jl manual](https://juliagraphics.github.io/Gtk.jl/latest/).
  * How-to guides: see [Using Gtk4 outside the REPL](@ref) and following pages for practical discussions of various sticky issues when using Gtk4.jl.
  * Reference: see [Gtk4 Reference](@ref) for an API reference automatically generated from docstrings.
  * See [Breaking changes](@ref) for changes that may require updating code written for an earlier version of Gtk4.jl.
  * See [Differences between Gtk.jl and Gtk4.jl](@ref) for a summary of the differences between this package and Gtk.jl.

## History

This package and its documentation were adapted from Gtk.jl, which was written by [Jameson Nash and others](https://github.com/JuliaGraphics/Gtk.jl/contributors) and supported GTK versions 2 and 3. With version 4 there were so many changes to the GTK API that it would have been messy to try to support it and previous versions in the same package. Note that much of the GLib/GObject functionality that underlies GTK, now in the GObjects package, is largely the same code as in Gtk.jl. Some changes were made to try to take better advantage of GObject introspection or to remove old code that was no longer necessary in recent versions of Julia.
