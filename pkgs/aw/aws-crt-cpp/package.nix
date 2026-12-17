# C++ wrapper of the AWS Common Runtime. Nix's S3 store uses it for credentials
{ package, pkgs }:
package {
  name = "aws-crt-cpp";
  uses = [ "cmake" ];
  cmake.defs = {
    BUILD_SHARED_LIBS = true;
    BUILD_TESTING = false;
    # the aws-c-* libraries are packages here, not the crt/ submodules
    BUILD_DEPS = false;
  };
  dependencies = [
    pkgs.aws-c-common
    pkgs.aws-c-cal
    pkgs.aws-c-io
    pkgs.aws-c-http
    pkgs.aws-c-mqtt
    pkgs.aws-c-auth
    pkgs.aws-checksums
    pkgs.aws-c-event-stream
    pkgs.aws-c-s3
    pkgs.aws-c-sdkutils
  ];
  # its cmake config calls find_dependency on these
  exports.propagate = [
    pkgs.aws-c-http
    pkgs.aws-c-mqtt
    pkgs.aws-c-cal
    pkgs.aws-c-auth
    pkgs.aws-c-common
    pkgs.aws-c-io
    pkgs.aws-checksums
    pkgs.aws-c-event-stream
    pkgs.aws-c-s3
  ];
  tests.run = false;
}
