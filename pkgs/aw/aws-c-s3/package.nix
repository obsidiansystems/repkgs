# The AWS Common Runtime's S3 client
{ package, pkgs }:
package {
  name = "aws-c-s3";
  uses = [ "cmake" ];
  cmake.defs = {
    BUILD_SHARED_LIBS = true;
    BUILD_TESTING = false;
  };
  dependencies = [
    pkgs.aws-c-common
    pkgs.aws-c-io
    pkgs.aws-c-http
    pkgs.aws-c-auth
    pkgs.aws-checksums
  ];
  # its cmake config calls find_dependency on these
  exports.propagate = [
    pkgs.aws-c-common
    pkgs.aws-c-io
    pkgs.aws-c-http
    pkgs.aws-c-auth
    pkgs.aws-checksums
  ];
  tests.run = false;
}
