# netCDF's C library, with netCDF-4 (HDF5) storage, for Delft3D FM. No DAP or byte-range
# remote access: those want curl, and the models read local files
{
  package,
  pkgs,
}:
package {
  name = "netcdf-c";
  # no install prefix compiled in: the default plugin path and the settings text named it
  patches = [ ./relocatable.patch ];
  uses = [ "cmake" ];
  cmake.defs = {
    NETCDF_ENABLE_HDF5 = true;
    NETCDF_ENABLE_DAP = false;
    NETCDF_ENABLE_BYTERANGE = false;
    NETCDF_ENABLE_NCZARR = false;
    NETCDF_ENABLE_PLUGINS = false;
    NETCDF_ENABLE_TESTS = false;
    NETCDF_BUILD_UTILITIES = true;
    NETCDF_ENABLE_DOXYGEN = false;
    BUILD_TESTING = false;
  };
  dependencies = [
    pkgs.hdf5
    pkgs.zlib
  ];
}
