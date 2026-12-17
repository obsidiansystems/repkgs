# imports Zoner Callisto/Draw documents
{ package, pkgs }:
package {
  name = "libzmf";
  uses = [ "autotools" ];
  autotools.flags = [
    "--disable-werror"
    "--without-docs"
    "--disable-tests"
  ];
  dependencies = [
    pkgs.librevenge
    pkgs.icu
    pkgs.boost
    pkgs.libpng
    pkgs.zlib
  ];
}
