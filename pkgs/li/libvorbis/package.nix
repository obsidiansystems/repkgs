{ package, pkgs }:
package {
  name = "libvorbis";
  uses = [ "cmake" ];
  cmake.defs = {
    CMAKE_POLICY_VERSION_MINIMUM = "3.5"; # cmake_minimum_required 2.8.12
  };
  dependencies = [ pkgs.libogg ];
  tests.version = false; # a library
}
