# netCDF's Fortran API over netcdf-c, for Delft3D FM. Compiled with LLVM flang (flang-rt's
# jig-fronted bin/flang, by path as openblas does)
{
  package,
  pkgs,
}:
package {
  name = "netcdf-fortran";
  uses = [ "cmake" ];
  platforms.libc = [
    "glibc"
    "musl"
    "mingw"
  ];
  cmake.defs = {
    CMAKE_Fortran_COMPILER = "${pkgs.flang-rt}/bin/flang";
    ENABLE_TESTS = false;
    BUILD_EXAMPLES = false;
    ENABLE_DOXYGEN = false;
  };
  # its CMake looks HDF5 up itself, as netcdf-c was built with it
  dependencies = [
    pkgs.netcdf-c
    pkgs.hdf5
  ];
}
