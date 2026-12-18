# the Argon2 password hash, reference implementation. Plain Makefile; the msvc ABI is argon2.nu
{
  package,
  platform,
  lib,
}:
let
  msvc = platform.abi == "msvc";
in
package (
  {
    name = "argon2";
    uses = lib.on (!msvc) [ "make" ];
    make = lib.on (!msvc) {
      flags = [
        "CC=cc"
        "AR=llvm-ar"
        "LIBRARY_REL=lib"
        "OPTTARGET=none" # no -march=native
      ]
      # the Makefile picks the library's suffix from `uname -s`, which busybox-w32 answers
      # with `Windows_NT`, a name it doesn't know; and its program needs its `.exe` named
      ++ lib.on (platform.os == "windows") [
        "KERNEL_NAME=MINGW"
        "RUN=argon2.exe"
      ];
      testTarget = [ "test" ];
    };
    tests.version = false; # bin/argon2 has no --version
  }
  // lib.on msvc {
    phases = [ "argon2.msvc" ];
    install = {
      "bin/" = [
        "argon2.exe"
        "argon2.dll"
      ];
      "lib/argon2.lib" = "argon2.lib";
      "lib/pkgconfig/" = [ "libargon2.pc" ];
      "include/" = [ "include/argon2.h" ];
    };
  }
)
