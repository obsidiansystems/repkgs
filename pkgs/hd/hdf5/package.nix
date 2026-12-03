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
  # On mingw, FLT16_MAX and friends come only from clang's float.h, and only with this macro,
  # which HDF5's _Float16 check defines but its compile does not
  // on (platform.os == "windows") { CMAKE_C_FLAGS = "-D__STDC_WANT_IEC_60559_TYPES_EXT__"; };
  dependencies = [ pkgs.zlib ];
}
