{
  package,
  pkgs,
  platform,
}:
let
  windows = platform.os == "windows";
in
package {
  name = "boost";
  source = if windows then "windows" else "default";
  uses = [ "cmake" ];
  # libc++ _LIBCPP_BEGIN_NAMESPACE_STD opens a clang attribute region
  # triggering unused attribute warnings spam in build log
  cc.cxxflags = [ "-Wno-pragma-clang-attribute" ];
  cmake.defs = {
    BOOST_ENABLE_MPI = false;
    BOOST_ENABLE_PYTHON = false;
  };
  patches = [
    ./upstream-redis-cmath.patch
  ]
  # 66b967a: -lmswsock -lbcrypt on mingw, in 1.93
  ++ (if windows then [ ] else [ ./upstream-cobalt-mingw-libs.patch ]);
  dependencies = [
    pkgs.zlib
    pkgs.bzip2
    pkgs.zstd
    pkgs.openssl
  ];
  tests.run = false; # hours
}
