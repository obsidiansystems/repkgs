# 2D graphics library. No X11, Quartz or Win32 surfaces here: images, PDF, PostScript and SVG
{ package, pkgs }:
package {
  name = "cairo";
  uses = [ "meson" ];
  meson.defs = {
    freetype = "enabled";
    fontconfig = "enabled";
    png = "enabled";
    zlib = "enabled";
    xlib = "disabled";
    xcb = "disabled";
    glib = "disabled";
    spectre = "disabled";
    lzo = "disabled";
    tests = "disabled"; # wants poppler and librsvg to compare against
    gtk_doc = false;
  };
  dependencies = [
    pkgs.pixman
    pkgs.fontconfig
    pkgs.freetype
    pkgs.libpng
    pkgs.zlib
  ];
  exports.propagate = [
    pkgs.pixman
    pkgs.fontconfig
    pkgs.freetype
    pkgs.libpng
  ];
}
