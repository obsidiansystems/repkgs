# imports Microsoft Visio diagrams
{ package, pkgs, buildPkgs }:
package {
  name = "libvisio";
  uses = [ "autotools" ];
  autotools.flags = [
    "--disable-werror"
    "--without-docs"
    "--disable-tests"
  ];
  dependencies = [
    pkgs.librevenge
    pkgs.libxml2
    pkgs.icu
    pkgs.boost
  ];
  buildDependencies = [
    buildPkgs.gperf
    buildPkgs.perl
  ];
}
