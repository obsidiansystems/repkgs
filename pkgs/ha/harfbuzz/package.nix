# text shaping engine
{ package, pkgs }:
package {
  name = "harfbuzz";
  uses = [ "meson" ];
  meson.defs = {
    icu = "enabled";
    graphite2 = "enabled";
    freetype = "enabled";
    glib = "disabled";
    gobject = "disabled";
    cairo = "disabled";
    chafa = "disabled";
    introspection = "disabled";
    docs = "disabled";
    tests = "enabled";
    utilities = "disabled"; # they want glib
  };
  dependencies = [
    pkgs.freetype
    pkgs.graphite2
    pkgs.icu
  ];
}
