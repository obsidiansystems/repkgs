# The AWS Common Runtime's HPACK (HTTP/2 header) compression
{ package, pkgs }:
package {
  name = "aws-c-compression";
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
