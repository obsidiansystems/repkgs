# The AWS Common Runtime's HTTP/1.1 and HTTP/2 client
{ package, pkgs }:
package {
  name = "aws-c-http";
  uses = [ "cmake" ];
  cmake.defs = {
    BUILD_SHARED_LIBS = true;
    BUILD_TESTING = false;
  };
  dependencies = [
    pkgs.aws-c-common
    pkgs.aws-c-io
    pkgs.aws-c-compression
  ];
  # its cmake config calls find_dependency on these
  exports.propagate = [
    pkgs.aws-c-common
    pkgs.aws-c-io
    pkgs.aws-c-compression
  ];
  tests.run = false;
}
