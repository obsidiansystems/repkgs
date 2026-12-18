# header-only constexpr containers
{ package }:
package {
  name = "frozen";
  uses = [ "cmake" ];
  cmake.defs = {
    "frozen.benchmark" = false;
    "frozen.tests" = false;
  };
  phases.remove = [
    "cmake.build"
    "cmake.test"
  ];
}
