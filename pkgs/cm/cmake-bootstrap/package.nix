# cmake built by its ./bootstrap (make, bundled libraries), for the build machine only: the cmake
# that builds zlib, zstd, expat, curl, libarchive and then cmake proper, which link those
{
  package,
  toolchain,
  platform,
  on,
}:
package {
  name = "cmake-bootstrap";
  uses = [ "make" ];
  patches = on (platform.os == "windows") [ ./bootstrap-busybox-w32.patch ];
  make.configureScript = "bootstrap";
  # MSYS Makefiles writes /c/... paths, which only MSYS's sh resolves
  make.configureFlags = on (platform.os == "windows") [ "--generator=Unix Makefiles" ] ++ [
    "--no-system-libs"
    "--no-qt-gui"
    "--docdir=share/doc/cmake"
    "--mandir=share/man"
    "--"
    "-DCMAKE_USE_OPENSSL=OFF"
    "-DBUILD_TESTING=OFF"
    "-DCMake_BUILD_LTO=OFF"
    "-DCMAKE_SYSTEM_PREFIX_PATH=${toolchain.sysroot}"
  ]
  # cmake finds share/cmake-* only from a dir named bin, and a PE launcher for the libc++ DLL would
  # move it to bin/.real
  ++ on (platform.os == "windows") [ "-DCMAKE_EXE_LINKER_FLAGS=-static" ];
  platforms.cross = false;
  tests.run = false;
  bin = [
    "cmake"
    "ctest"
    "cpack"
  ];
}
