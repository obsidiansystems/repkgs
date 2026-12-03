# GDAL, minimal, for Delft3D FM: the core raster and vector drivers plus Shapefile, with its own
# copies of json-c and libgeotiff so neither needs a package. No language bindings
{
  package,
  pkgs,
}:
package {
  name = "gdal";
  # std::strtoull and std::atomic without their headers, which libc++ does not include
  # transitively
  patches = [
    ./missing-includes.patch
    # data, plugin and config directories relative to libgdal (reloc.h), no GDAL_PREFIX
    ./relocatable.patch
  ];
  uses = [ "cmake" ];
  cmake.defs = {
    GDAL_BUILD_OPTIONAL_DRIVERS = false;
    OGR_BUILD_OPTIONAL_DRIVERS = false;
    OGR_ENABLE_DRIVER_SHAPE = true;
    GDAL_USE_JSONC_INTERNAL = true;
    GDAL_USE_GEOTIFF_INTERNAL = true;
    GDAL_USE_EXTERNAL_LIBS = false;
    GDAL_USE_TIFF = true;
    GDAL_USE_ZLIB = true;
    GDAL_USE_SQLITE3 = true;
    BUILD_PYTHON_BINDINGS = false;
    BUILD_JAVA_BINDINGS = false;
    BUILD_CSHARP_BINDINGS = false;
    BUILD_TESTING = false;
  };
  # gdal-config names the install prefix; dependents use GDAL's CMake config or gdal.pc
  phases.after."cmake.install" = [
    {
      name = "no-gdal-config";
      run = ''
        rm $"($c.out)/bin/gdal-config"
      '';
    }
  ];
  dependencies = [
    pkgs.proj
    pkgs.libtiff
    pkgs.sqlite
    pkgs.zlib
  ];
}
