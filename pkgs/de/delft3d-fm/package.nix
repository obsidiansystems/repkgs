# Delft3D FM's computational core (D-Flow FM, D-WAQ, D-Waves, DIMR and the rest of upstream's
# fm-suite), from Deltares' open-source release. The graphical D-HYDRO Suite is not part of it.
# Built serially (no MPI or PETSc) with LLVM flang. The patches are the `build-with-repkgs`
# branch of github.com/obsidiansystems/Delft3D, exported with `git format-patch`
{
  package,
  pkgs,
  platform,
}:
package {
  name = "delft3d-fm";
  # every patch in this directory, in order (git format-patch numbering)
  patches = map (f: ./. + "/${f}") (
    builtins.sort builtins.lessThan (
      builtins.filter (f: builtins.match ".*\\.patch" f != null) (builtins.attrNames (builtins.readDir ./.))
    )
  );
  uses = [ "cmake" ];
  cmake.root = "src/cmake";
  cmake.defs = {
    CONFIGURATION_TYPE = "fm-suite";
    D3D_SERIAL = true;
    D3D_WITHOUT_CONAN = true;
    D3D_WITHOUT_FBC = true; # needs Xerces-C and a prebuilt xsd
    # clang-scan-deps parses the compile line without running cc (jig), so it misses the sysroot;
    # no C++ modules here anyway
    CMAKE_CXX_SCAN_FOR_MODULES = false;
    CMAKE_Fortran_COMPILER = "${pkgs.flang-rt}/bin/flang";
    # flang links -fopenmp with -lomp but, unlike cc, finds no dependency library directories
    # OpenMP's Fortran modules, which flang looks for only in its own resource directory;
    # appended to every Fortran compile, as flang.cmake overwrites CMAKE_Fortran_FLAGS
    # and netCDF's, for targets that use a module (m_ec_provider) built against netcdf.mod without
    # linking netCDF-Fortran themselves, which upstream's Conan setup lets them find
    CMAKE_Fortran_STANDARD_INCLUDE_DIRECTORIES = "${pkgs.libomp-fortran}/lib/clang/23/finclude/flang/${platform.clangTarget};${pkgs.netcdf-fortran}/include";
    CMAKE_EXE_LINKER_FLAGS = "-L${pkgs.libomp}/lib";
    CMAKE_SHARED_LINKER_FLAGS = "-L${pkgs.libomp}/lib";
    CMAKE_MODULE_LINKER_FLAGS = "-L${pkgs.libomp}/lib";
  };
  tests.version = false;
  dependencies = [
    pkgs.zlib
    pkgs.hdf5
    pkgs.netcdf-c
    pkgs.netcdf-fortran
    pkgs.expat
    pkgs.libtiff
    pkgs.proj
    pkgs.gdal
    pkgs.boost
    pkgs.precice
    pkgs.petsc # serial
    pkgs.pugixml
    pkgs.util-linux # libuuid
    pkgs.libomp
    pkgs.libomp-fortran # omp_lib.mod for flang
    pkgs.googletest
  ];
}
