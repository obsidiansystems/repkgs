{ package }:
package {
  name = "libmad";
  uses = [ "cmake" ];
  cmake.defs = {
    CMAKE_POLICY_VERSION_MINIMUM = "3.5"; # cmake_minimum_required 3.1
    EXAMPLE = false;
  };
  tests.version = false; # a library
}
