# imports AbiWord documents
{ package, pkgs, buildPkgs }:
package {
  name = "libabw";
  uses = [ "autotools" ];
  autotools.flags = [
    "--disable-werror"
    "--without-docs"
  ];
  dependencies = [
    pkgs.librevenge
    pkgs.libxml2
    pkgs.zlib
    pkgs.boost
  ];
  buildDependencies = [
    buildPkgs.gperf
    buildPkgs.perl
  ];
}
