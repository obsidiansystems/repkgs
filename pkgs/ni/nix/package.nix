{
  package,
  pkgs,
  buildPkgs,
  platform,
  on,
}:
let
  windows = platform.os == "windows";
in
package {
  name = "nix";
  # Windows builds the fixes branch, which no release has yet (sources.toml)
  source = if windows then "windows" else "default";
  uses = [ "meson" ];
  meson.defs = {
    unit-tests = false;
    functional-tests = false;
    json-schema-checks = false;
    doc-gen = false;
    "nix:mimalloc" = "enabled";
  }
  // on (platform.cpu == "x86_64") { "libutil:cpuid" = "enabled"; }
  // on (platform.os == "linux") { "libstore:seccomp-sandboxing" = "enabled"; }
  # lowdown and editline need POSIX
  // on windows {
    "libcmd:markdown" = "disabled";
    "libcmd:readline-flavor" = "readline";
    # S3 credentials (the profile, SSO, IMDS) through aws-crt-cpp; S3 itself is curl's
    "libstore:s3-aws-auth" = "enabled";
  };
  dependencies = [
    pkgs.bzip2
    pkgs.curl
    pkgs.libarchive
    pkgs.openssl
    pkgs.sqlite
    pkgs.xz
    pkgs.zlib
    pkgs.zstd
    pkgs.bdw-gc
    pkgs.blake3
    pkgs.boost
    pkgs.libsodium
    pkgs.brotli
    pkgs.nlohmann-json
    pkgs.libgit2
    pkgs.toml11
    pkgs.mimalloc
  ]
  ++ (
    if windows then
      [
        pkgs.readline
        pkgs.aws-crt-cpp
      ]
    else
      [
        pkgs.lowdown
        pkgs.editline
      ]
  )
  ++ on (platform.cpu == "x86_64") [ pkgs.libcpuid ]
  ++ on (platform.os == "linux") [ pkgs.libseccomp ];
  buildDependencies = [
    buildPkgs.bison
    buildPkgs.cmake
    # the fixes branch's lexer is re2c's
    (if windows then buildPkgs.re2c else buildPkgs.flex)
  ];
  # the fixes branch has the nodiscard casts already, and no systemd unit for Windows
  patches =
    if windows then
      [ ./relocatable-windows.patch ]
    else
      [
        ./upstream-clang23-nodiscard.patch
        ./relocatable.patch
      ];
  tests.run = false;
  # the fixes branch is ahead of the pinned version
  tests.version = !windows;
}
