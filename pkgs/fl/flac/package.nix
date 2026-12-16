# libFLAC alone: the C library, for decoders (chocolate-quake's music). No flac/metaflac
# programs, no C++ binding, no Ogg FLAC
{ package }:
package {
  name = "flac";
  uses = [ "cmake" ];
  cmake.defs = {
    BUILD_CXXLIBS = false;
    BUILD_PROGRAMS = false;
    BUILD_EXAMPLES = false;
    BUILD_DOCS = false;
    INSTALL_MANPAGES = false;
    WITH_OGG = false;
  };
  tests.version = false; # a library
}
