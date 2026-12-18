# OpenBSD's fork of OpenSSL. Win32-OpenSSH is written against it (upstream builds it from vcpkg)
{
  package,
  buildPkgs,
  platform,
  lib,
}:
package {
  name = "libressl";
  uses = [ "cmake" ];
  cmake.tool = buildPkgs.cmake-bootstrap;
  # the libraries alone, static: what Win32-OpenSSH links into each program
  cmake.flags = [
    "-DLIBRESSL_APPS=OFF"
    "-DLIBRESSL_TESTS=OFF"
    "-DBUILD_SHARED_LIBS=OFF"
  ];
  # check_include_files finds an endian.h for a windows target (the sysroot's), whose byte-order
  # functions are not there; compat/endian.h has them for _WIN32 without it
  cmake.defs = lib.on (platform.os == "windows") {
    HAVE_ENDIAN_H = false;
  };
  tests.run = false;
}
