# The AWS Common Runtime's CRC32, CRC32C and CRC64 checksums
{ package, pkgs }:
package {
  name = "aws-checksums";
  uses = [ "cmake" ];
  cmake.defs = {
    BUILD_SHARED_LIBS = true;
    BUILD_TESTING = false;
  };
  dependencies = [
    pkgs.aws-c-common
  ];
  # its cmake config calls find_dependency on these
  exports.propagate = [
    pkgs.aws-c-common
  ];
  tests.run = false;
}
