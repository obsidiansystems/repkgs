# The AWS Common Runtime's credential providers and SigV4 signing
{ package, pkgs }:
package {
  name = "aws-c-auth";
  uses = [ "cmake" ];
  cmake.defs = {
    BUILD_SHARED_LIBS = true;
    BUILD_TESTING = false;
  };
  dependencies = [
    pkgs.aws-c-common
    pkgs.aws-c-io
    pkgs.aws-c-http
    pkgs.aws-c-cal
    pkgs.aws-c-sdkutils
  ];
  # its cmake config calls find_dependency on these
  exports.propagate = [
    pkgs.aws-c-common
    pkgs.aws-c-io
    pkgs.aws-c-http
    pkgs.aws-c-cal
    pkgs.aws-c-sdkutils
  ];
  tests.run = false;
}
