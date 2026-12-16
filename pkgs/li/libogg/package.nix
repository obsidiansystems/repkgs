{
  package,
  platform,
  on,
}:
package {
  name = "libogg";
  uses = [ "cmake" ];
  cmake.defs = {
    INSTALL_DOCS = false;
  }
  # win32/ogg.def names the DLL `ogg.dll`, so that is what importers look for
  // on (platform.os == "windows") {
    CMAKE_SHARED_LIBRARY_PREFIX = "";
  };
  tests.version = false; # a library
}
