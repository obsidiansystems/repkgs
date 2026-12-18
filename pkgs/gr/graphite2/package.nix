# SIL Graphite, a smart font rendering engine
{ package }:
package {
  name = "graphite2";
  uses = [ "cmake" ];
  patches = [ ./no-libgcc.patch ];
  tests.run = false; # its tests want python with fonttools
}
