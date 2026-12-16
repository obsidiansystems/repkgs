# The AWS Common Runtime's event stream encoding
{ package, pkgs }:
package {
  name = "aws-c-event-stream";
  uses = [ "cmake" ];
  cmake.defs = {
    BUILD_SHARED_LIBS = true;
    BUILD_TESTING = false;
  };
  dependencies = [
    pkgs.aws-c-common
    pkgs.aws-c-io
    pkgs.aws-checksums
  ];
  # its cmake config calls find_dependency on these
  exports.propagate = [
    pkgs.aws-c-common
    pkgs.aws-c-io
    pkgs.aws-checksums
  ];
  tests.run = false;
}
