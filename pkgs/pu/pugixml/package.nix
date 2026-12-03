# pugixml, a light C++ XML parser, for Delft3D FM
{ package }:
package {
  name = "pugixml";
  uses = [ "cmake" ];
  cmake.defs = {
    BUILD_SHARED_LIBS = true;
    PUGIXML_BUILD_TESTS = false;
  };
  tests.version = false; # a library
}
