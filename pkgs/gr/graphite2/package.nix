# SIL Graphite, a smart font rendering engine
{ package, buildPkgs }:
package {
  name = "graphite2";
  uses = [ "cmake" ];
  patches = [ ./no-libgcc.patch ];
  buildDependencies = [ buildPkgs.cpython ]; # the tests compare with python scripts
  tests.run = false; # its tests want fonttools
}
