# multi-dimensional data structures, header-only
{ package }:
package {
  name = "mdds";
  uses = [ "autotools" ];
  tests.run = false; # the suite compiles for minutes and wants boost
}
