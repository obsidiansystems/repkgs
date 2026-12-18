# header-only number parsing (from_chars for floats)
{ package }:
package {
  name = "fast-float";
  uses = [ "cmake" ];
  phases.remove = [
    "cmake.build"
    "cmake.test"
  ];
}
