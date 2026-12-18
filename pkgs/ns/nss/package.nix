# Network Security Services: TLS, PKCS #11, certificates and S/MIME. Its own make system, which
# builds into dist/ and has no install step
{
  package,
  pkgs,
  buildPkgs,
  platform,
  on,
}:
let
  bits64 = builtins.elem platform.cpu [
    "x86_64"
    "aarch64"
    "riscv64"
  ];
in
package {
  name = "nss";
  uses = [ "make" ];
  make.root = "nss";
  # not nss_build_all, which builds the bundled NSPR first
  make.buildTarget = [ "all" ];
  make.flags = [
    "CC=cc"
    "CCC=c++"
    "BUILD_OPT=1"
    "NSS_ENABLE_WERROR=0"
    "NSS_DISABLE_GTESTS=1"
    "NSS_USE_SYSTEM_SQLITE=1"
    "USE_SYSTEM_ZLIB=1"
    "ZLIB_LIBS=-lz"
    "NSDISTMODE=copy" # dist/ holds copies, not symlinks into the tree
  ]
  ++ on bits64 [ "USE_64=1" ];
  phases.before."make.build" = [ "nss.nspr" ];
  phases.replace."make.install" = [ "nss.install" ];
  tests.run = false; # all.sh, hours of TLS and certificate suites
  dependencies = [
    pkgs.nspr
    pkgs.sqlite
    pkgs.zlib
  ];
  exports.propagate = [ pkgs.nspr ]; # nss.pc requires nspr
  buildDependencies = [
    buildPkgs.perl
    buildPkgs.cpython314 # coreconf's scripts
  ];
}
