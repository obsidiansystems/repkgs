{ package }:
package {
  name = "libogg";
  uses = [ "cmake" ];
  cmake.defs = {
    INSTALL_DOCS = false;
  };
  tests.version = false; # a library
}
