{ package, pkgs, ... }:
package {
  name = "json-glib";
  uses = [ "meson" ];
  # json-glib-format and -validate find their translations relative to themselves
  patches = [ ./relocatable.patch ];
  meson.defs = {
    introspection = "disabled";
    documentation = "disabled";
    man = false;
    nls = "disabled";
    installed_tests = false; # .test files naming their own paths
  };
  dependencies = [ pkgs.glib ];
}
