# The AWS Common Runtime's cryptography: hashes, HMAC, ECC, RSA. On Windows over BCrypt and on
# macOS over CommonCrypto, elsewhere over a libcrypto
{
  package,
  pkgs,
  platform,
  on,
}:
let
  libcrypto = platform.os != "windows" && platform.os != "macos";
in
package {
  name = "aws-c-cal";
  uses = [ "cmake" ];
  cmake.defs = {
    BUILD_SHARED_LIBS = true;
    BUILD_TESTING = false;
  }
  # upstream's default libcrypto is AWS-LC's; OpenSSL's has what it needs
  // on libcrypto { USE_OPENSSL = true; };
  dependencies = [ pkgs.aws-c-common ] ++ on libcrypto [ pkgs.openssl ];
  # its cmake config calls find_dependency on these
  exports.propagate = [ pkgs.aws-c-common ] ++ on libcrypto [ pkgs.openssl ];
  tests.run = false;
}
