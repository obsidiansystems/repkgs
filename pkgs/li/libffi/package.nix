{
  package,
  platform,
  lib,
  on,
}:
let
  msvc = platform.abi == "msvc";
in
package (
  {
    name = "libffi";
  }
  // lib.on (!msvc) {
    uses = [ "autotools" ];
    patches = on (platform.os == "windows") [ ./no-bindir.patch ];
    # decided from `ld --help`, which lists ELF options whatever lld targets
    autotools.flags = on (platform.binfmt != "elf") [ "--disable-symvers" ];
  }
  # configure knows the MSVC ABI only through msvcc.sh under cygwin: libffi.nu compiles the
  # x86_64 Windows sources itself, as libffi-8.dll, the name CPython's PCbuild links
  // lib.on msvc {
    platforms.cpu = [ "x86_64" ];
    phases = [ "libffi.msvc" ];
  }
)
