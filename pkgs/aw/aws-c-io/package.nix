# The AWS Common Runtime's event loops, sockets and TLS. TLS is Schannel's on Windows, the
# Security framework's on macOS, and s2n-tls's elsewhere
{
  package,
  pkgs,
  platform,
  on,
}:
let
  s2n = platform.os != "windows" && platform.os != "macos";
in
package {
  name = "aws-c-io";
  uses = [ "cmake" ];
  cmake.defs = {
    BUILD_SHARED_LIBS = true;
    BUILD_TESTING = false;
  };
  dependencies = [
    pkgs.aws-c-common
    pkgs.aws-c-cal
  ]
  ++ on s2n [ pkgs.s2n-tls ];
  # its cmake config calls find_dependency on these
  exports.propagate = [
    pkgs.aws-c-common
    pkgs.aws-c-cal
  ]
  ++ on s2n [ pkgs.s2n-tls ];
  tests.run = false;
}
