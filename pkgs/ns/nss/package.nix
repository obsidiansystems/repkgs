# Network Security Services: TLS, PKCS #11, certificates and S/MIME. Its own make system, which
# builds into dist/ and has no install step; on MSVC its gyp/ninja build (nssmsvc.nu)
{
  package,
  pkgs,
  buildPkgs,
  platform,
  toolchain,
  fetch,
  on,
}:
let
  bits64 = builtins.elem platform.cpu [
    "x86_64"
    "aarch64"
    "riscv64"
  ];
  msvc = platform.abi == "msvc";
  # the MSVC runtime and SDK with the SDK's tools (mt, rc), which gyp's link rules run and the
  # toolchain's own sysroot leaves out
  windowsSdk = fetch.windowsSdk {
    manifest = pkgs.windows-sdk.sources.fetch "default";
    arch = platform.cpu;
    extras = [ "tools" ];
  };
in
package (
  {
    name = "nss";
    tests.run = false; # all.sh, hours of TLS and certificate suites
    exports.propagate = [ pkgs.nspr ]; # nss.pc requires nspr
  }
  // (
    if msvc then
      {
        # freebl's MASM for llvm-ml (llvm-ml64), the assembler here: each also assembles with ml64
        patches = [
          ./masm-aes-llvm-ml.patch
          ./masm-gcm-llvm-ml.patch
          ./masm-comba-llvm-ml.patch
        ];
        # gyp's clang_cl mode: clang-cl, lld-link and llvm-lib, as build.sh --clang-cl uses them
        phases = [
          "nssmsvc.gyp"
          "nssmsvc.build"
          "nssmsvc.install"
        ];
        env = {
          CLANG_CL = "${pkgs.clang-cl}/bin/clang-cl.exe";
          LLD_LINK = "${pkgs.clang-cl}/bin/lld-link.exe";
          LLVM_LIB = "${toolchain.llvm}/bin/llvm-lib.exe";
          NSS_WINDOWS_SDK = "${windowsSdk}";
          # gyp, and gyp-win-tool in the generated rules: the build platform's Python, which is
          # its MSVC build and so cannot be among the build dependencies
          NSS_PYTHON = "${buildPkgs.cpython}/python.exe";
          NSS_GYP = "${buildPkgs.python-gyp-next}";
          # the link pool by hand: gyp would size it from the memory, through ctypes, which this
          # Python has not got
          GYP_LINK_CONCURRENCY = "4";
        };
        dependencies = [
          pkgs.nspr
          pkgs.sqlite
          pkgs.zlib
        ];
        buildDependencies = [
          buildPkgs.python-gyp-next
          buildPkgs.ninja
          buildPkgs.perl # certdata.perl, the built-in roots
        ];
      }
    else
      {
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
        dependencies = [
          pkgs.nspr
          pkgs.sqlite
          pkgs.zlib
        ];
        buildDependencies = [
          buildPkgs.perl
          buildPkgs.cpython314 # coreconf's scripts
        ];
      }
  )
)
