{
  package,
  pkgs,
  buildPkgs,
}:
package {
  name = "fontconfig";
  uses = [ "meson" ];
  meson.defs = {
    doc = "disabled";
    nls = "disabled";
    tests = "disabled";
    # fc-cache over fonts the build machine happens to have is no part of the package
    cache-build = "disabled";
    xml-backend = "expat";
    # the system's configuration and fonts, never a store path: the same /etc/fonts the rest of
    # the machine reads, and its cache in /var/cache/fontconfig
    sysconfdir = "/etc";
    localstatedir = "/var";
  };
  dependencies = [
    pkgs.freetype
    pkgs.expat
  ];
  buildDependencies = [ buildPkgs.gperf ];
}
