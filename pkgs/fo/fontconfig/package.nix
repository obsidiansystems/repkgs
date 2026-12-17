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
    # the templates that /etc/fonts/conf.d links into belong with that configuration: where
    # distributions keep them (a missing directory is skipped quietly)
    template-dir = "/usr/share/fontconfig/conf.avail";
  };
  dependencies = [
    pkgs.freetype
    pkgs.expat
  ];
  buildDependencies = [ buildPkgs.gperf ];
  # meson also installs fonts.conf and conf.d's links into sysconfdir, the machine's /etc, which is
  # not ours to write, as are the templates: stage it all and keep only the prefix
  phases.replace."meson.install" = {
    name = "install";
    run = ''
      let dest = $"($c.build)/dest"
      x meson install --no-rebuild --destdir $dest
      ^cp -r $"($dest)($c.out)/." $c.out
    '';
  };
}
