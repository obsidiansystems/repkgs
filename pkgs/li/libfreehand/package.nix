# imports Aldus/Macromedia FreeHand drawings
{ package, pkgs, buildPkgs }:
package {
  name = "libfreehand";
  uses = [ "autotools" ];
  autotools.flags = [
    "--disable-werror"
    "--without-docs"
    "--disable-tests"
  ];
  dependencies = [
    pkgs.librevenge
    pkgs.boost
    pkgs.icu
    pkgs.lcms2
    pkgs.zlib
  ];
  buildDependencies = [
    buildPkgs.gperf
    buildPkgs.perl
  ];
}
