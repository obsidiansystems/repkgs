# preCICE, the coupling library Delft3D FM links (its Fortran bindings are built by Delft3D).
# Serial: no MPI, PETSc or Python
{
  package,
  pkgs,
}:
package {
  name = "precice";
  uses = [ "cmake" ];
  cmake.defs = {
    PRECICE_FEATURE_MPI_COMMUNICATION = false;
    PRECICE_FEATURE_PETSC_MAPPING = false;
    PRECICE_FEATURE_PYTHON_ACTIONS = false;
    PRECICE_FEATURE_GINKGO_MAPPING = false;
    PRECICE_BINDINGS_C = true;
    PRECICE_BINDINGS_FORTRAN = false;
    BUILD_TESTING = false;
  };
  tests.version = false; # a library
  dependencies = [
    pkgs.boost
    pkgs.eigen
    pkgs.libxml2
  ];
}
