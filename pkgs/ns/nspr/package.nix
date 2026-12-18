# Netscape Portable Runtime, the platform layer under NSS
{ package, platform, on }:
let
  bits64 = builtins.elem platform.cpu [
    "x86_64"
    "aarch64"
    "riscv64"
  ];
  # configure and libtool know no MSVC (outside MSYS): there, the libraries through cmake.patch
  msvc = platform.abi == "msvc";
in
package (
  {
    name = "nspr";
    uses = [ (if msvc then "cmake" else "autotools") ];
    patches = on msvc [ ./cmake.patch ];
    tests.run = false; # no `check` target
  }
  // (
    if msvc then
      { cmake.root = "repkgs"; }
    else
      {
        autotools.root = "nspr";
        # without it configure builds for the 32-bit ABI even on a 64-bit host
        autotools.flags = [
          "--disable-debug" # a debug build is the default
          "--enable-optimize"
        ]
        ++ on bits64 [ "--enable-64bit" ];
      }
  )
)
