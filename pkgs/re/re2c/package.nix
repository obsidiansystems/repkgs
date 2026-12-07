{ package }:
package {
  name = "re2c";
  uses = [ "cmake" ];
  # the tests are what wants python
  cmake.defs.RE2C_BUILD_TESTS = false;
  # the stdlib dir (include/*.re) relative to the binary
  patches = [ ./relocatable.patch ];
}
