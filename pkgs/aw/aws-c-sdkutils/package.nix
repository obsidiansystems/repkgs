# The AWS Common Runtime's SDK utilities: profile files, endpoint rules
{ package, pkgs }:
package {
  name = "aws-c-sdkutils";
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
