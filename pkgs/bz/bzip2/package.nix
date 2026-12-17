# plain Makefile. `all` also runs the fresh binary as its test. The msvc ABI is bzip2.nu
{
  package,
  platform,
  lib,
}:
let
  msvc = platform.abi == "msvc";
  programs = [
    "bzip2"
    "bzip2recover"
  ];
in
package (
  {
    name = "bzip2";
    # every ABI the set has. Spelled out, with msvc added only for itself, so that the other
    # platforms keep their derivations
    platforms.abi = [
      "gnu"
      "apple"
    ]
    ++ lib.on msvc [ "msvc" ];
    uses = lib.on (!msvc) [ "make" ];
    make = lib.on (!msvc) {
      buildTarget = [
        "libbz2.a"
        "bzip2"
        "bzip2recover"
      ];
      flags = [
        "CC=cc"
        "AR=llvm-ar"
        "RANLIB=llvm-ranlib"
        "CFLAGS=-O2 -fPIC"
      ];
      inherit programs;
    };
  }
  // lib.on msvc {
    patches = [ ./msvc-dllimport.patch ];
    phases = [ "bzip2.msvc" ];
    install = {
      "bin/" = map (p: "${p}.exe") programs ++ [ "bz2.dll" ];
      "lib/bz2.lib" = "bz2.lib";
      "lib/pkgconfig/" = [ "bzip2.pc" ];
      "include/" = [ "bzlib.h" ];
    };
  }
)
