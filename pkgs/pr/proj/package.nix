# Cartographic projections, for GDAL and Delft3D FM. No network grids (curl), as upstream's
# Conan recipe for Delft3D has it. proj.db is generated with the sqlite3 program at build time
{
  package,
  pkgs,
  buildPkgs,
}:
package {
  name = "proj";
  uses = [ "cmake" ];
  cmake.defs = {
    ENABLE_CURL = false;
    ENABLE_TIFF = true;
    BUILD_TESTING = false;
    BUILD_APPS = true;
  };
  dependencies = [
    pkgs.sqlite
    pkgs.libtiff
  ];
  buildDependencies = [ buildPkgs.sqlite ];
}
