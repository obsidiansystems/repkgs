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
    BUILD_PROJSYNC = false; # downloads grids, so needs curl
    # PROJ finds ../share/proj next to its own library (dladdr, GetModuleFileNameW): no
    # install prefix compiled in
    EMBED_PROJ_DATA_PATH = false;
  };
  # no tool has --version: `proj` alone prints "Rel. <version>" but exits 1
  tests.version = false;
  dependencies = [
    pkgs.sqlite
    pkgs.libtiff
  ];
  buildDependencies = [ buildPkgs.sqlite ];
}
