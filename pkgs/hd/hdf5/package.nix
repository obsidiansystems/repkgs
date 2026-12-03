# HDF5's C library and high-level API, for netCDF-4 (and so Delft3D FM)
{
  package,
  pkgs,
  platform,
  on,
}:
package {
  name = "hdf5";
  # the build-settings text compiled into the library named the install prefix
  patches = [ ./no-install-point.patch ];
  uses = [ "cmake" ];
  cmake.defs = {
    HDF5_BUILD_HL_LIB = true;
    HDF5_BUILD_FORTRAN = false;
    HDF5_BUILD_CPP_LIB = false;
    HDF5_BUILD_JAVA = false;
    HDF5_BUILD_EXAMPLES = false;
    HDF5_BUILD_DOC = false;
    BUILD_TESTING = false;
    HDF5_ENABLE_Z_LIB_SUPPORT = true;
    HDF5_ENABLE_SZIP_SUPPORT = false;
  }
  # mingw's float.h has no FLT16_MAX, though clang has _Float16
  // on (platform.os == "windows") { HDF5_ENABLE_NONSTANDARD_FEATURE_FLOAT16 = false; };
  dependencies = [ pkgs.zlib ];
}
