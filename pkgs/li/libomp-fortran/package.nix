# OpenMP's Fortran modules (omp_lib.mod, omp_lib_kinds.mod, omp_lib.h) for flang, from the same
# LLVM release as libomp, which supplies the runtime library itself. Separate, so plain libomp
# needs no Fortran compiler
{
  package,
  pkgs,
  buildPkgs,
}:
package {
  name = "libomp-fortran";
  uses = [ "cmake" ];
  cmake.root = "runtimes";
  cmake.defs = {
    LLVM_ENABLE_RUNTIMES = "openmp";
    LLVM_INCLUDE_TESTS = false;
    LIBOMP_FORTRAN_MODULES_ONLY = true;
    OPENMP_ENABLE_LIBOMPTARGET = false;
    LIBOMP_OMPD_SUPPORT = false;
    OPENMP_ENABLE_TESTING = false;
    CMAKE_Fortran_COMPILER = "${pkgs.flang-rt}/bin/flang";
  };
  buildDependencies = [ buildPkgs.cpython ];
  tests.run = false;
  tests.version = false; # modules only
}
