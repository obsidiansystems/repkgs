{
  package,
  platform,
  on,
}:
package {
  name = "libogg";
  uses = [ "cmake" ];
  # win32/ogg.def named the DLL `ogg.dll` in the import library, while MinGW's naming builds
  # `libogg.dll`: importers (libvorbis) then looked for a DLL that is not there. Unnamed, as
  # libvorbis' own .def files are, the DLL keeps the name it is built with
  patches = on (platform.os == "windows") [ ./def-library-name.patch ];
  cmake.defs = {
    INSTALL_DOCS = false;
  };
  tests.version = false; # a library
}
