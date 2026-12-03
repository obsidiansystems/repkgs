# Eigen, header-only linear algebra, for preCICE (and so Delft3D FM)
{ package }:
package {
  name = "eigen";
  uses = [ "cmake" ];
  cmake.defs = {
    BUILD_TESTING = false;
    EIGEN_BUILD_DOC = false;
    EIGEN_BUILD_TESTING = false;
  };
  tests.version = false; # headers only
}
