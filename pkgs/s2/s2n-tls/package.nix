# AWS's TLS library, over a libcrypto. aws-c-io's TLS on Linux and the BSDs
{ package, pkgs }:
package {
  name = "s2n-tls";
  uses = [ "cmake" ];
  cmake.defs = {
    BUILD_SHARED_LIBS = true;
    BUILD_TESTING = false;
    UNSAFE_TREAT_WARNINGS_AS_ERRORS = false;
  };
  dependencies = [ pkgs.openssl ];
  # its cmake config calls find_dependency on it
  exports.propagate = [ pkgs.openssl ];
  # POSIX only
  platforms.os = [
    "linux"
    "freebsd"
  ];
  tests.run = false;
}
