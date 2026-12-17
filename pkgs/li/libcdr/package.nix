# imports CorelDRAW drawings
{ package, pkgs }:
package {
  name = "libcdr";
  uses = [ "autotools" ];
  autotools.flags = [
    "--disable-werror"
    "--without-docs"
    "--disable-tests"
  ];
  dependencies = [
    pkgs.librevenge
    pkgs.icu
    pkgs.lcms2
    pkgs.zlib
    pkgs.boost
  ];
}
