# Netscape Portable Runtime, the platform layer under NSS
{ package, platform, on }:
let
  bits64 = builtins.elem platform.cpu [
    "x86_64"
    "aarch64"
    "riscv64"
  ];
in
package {
  name = "nspr";
  uses = [ "autotools" ];
  autotools.root = "nspr";
  # without it configure builds for the 32-bit ABI even on a 64-bit host
  autotools.flags = [
    "--disable-debug" # a debug build is the default
    "--enable-optimize"
  ]
  ++ on bits64 [ "--enable-64bit" ];
  tests.run = false; # no `check` target
}
