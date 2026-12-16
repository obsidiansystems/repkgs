# The AWS Common Runtime's MQTT 3.1.1 and 5 client
{ package, pkgs }:
package {
  name = "aws-c-mqtt";
  uses = [ "cmake" ];
  cmake.defs = {
    BUILD_SHARED_LIBS = true;
    BUILD_TESTING = false;
  };
  dependencies = [
    pkgs.aws-c-common
    pkgs.aws-c-io
    pkgs.aws-c-http
  ];
  # its cmake config calls find_dependency on these
  exports.propagate = [
    pkgs.aws-c-common
    pkgs.aws-c-io
    pkgs.aws-c-http
  ];
  tests.run = false;
}
