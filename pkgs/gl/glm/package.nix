# OpenGL Mathematics, header-only
{ package }:
package {
  name = "glm";
  uses = [ "cmake" ];
  cmake.defs = {
    GLM_BUILD_LIBRARY = false;
    GLM_BUILD_TESTS = false;
  };
  phases.remove = [
    "cmake.build"
    "cmake.test"
  ];
}
