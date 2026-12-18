# 2D graphics library. No X11 or Quartz surfaces here: images, PDF, PostScript and SVG, and on
# Windows its Win32 surfaces and fonts
{
  package,
  pkgs,
  platform,
  on,
}:
let
  # fontconfig is how cairo finds fonts on Unix; Windows has its own font system (win32 backend)
  fc = platform.os != "windows";
in
package {
  name = "cairo";
  uses = [ "meson" ];
  patches = on (platform.abi == "msvc") [ ./clang-msvc-attribute.patch ];
  meson.defs = {
    freetype = "enabled";
    fontconfig = if fc then "enabled" else "disabled";
    png = "enabled";
    zlib = "enabled";
    xlib = "disabled";
    xcb = "disabled";
    glib = "disabled";
    spectre = "disabled";
    lzo = "disabled";
    tests = "disabled"; # wants poppler and librsvg to compare against
    gtk_doc = false;
  }
  // (
    # Windows' DirectWrite font backend; without it cairo's meson.build targets Windows 2000.
    # Its C++ is built as C++11 by default, older than the MSVC STL's headers allow
    if platform.os == "windows" then
      {
        dwrite = "enabled";
        cpp_std = "c++14"; # cairoint.h still says `register`, which C++17 dropped
      }
    else
      { }
  );
  dependencies = [
    pkgs.pixman
  ]
  ++ on fc [ pkgs.fontconfig ]
  ++ [
    pkgs.freetype
    pkgs.libpng
    pkgs.zlib
  ];
  exports.propagate = [
    pkgs.pixman
  ]
  ++ on fc [ pkgs.fontconfig ]
  ++ [
    pkgs.freetype
    pkgs.libpng
  ];
}
