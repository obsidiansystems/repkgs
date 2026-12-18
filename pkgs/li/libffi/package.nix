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
    # decided from `ld --help`, which lists ELF options whatever lld targets
    autotools.flags = on (platform.binfmt != "elf") [ "--disable-symvers" ];
    # configure.host adds `-bindir`, and libtool's func_relative_path never returns on `C:/`
    # paths under busybox-w32's bash; without it libtool puts the DLL in ../bin all the same
    autotools.makeFlags = on (platform.os == "windows") [ "AM_LTLDFLAGS=-no-undefined" ];
  }
  # configure knows the MSVC ABI only through msvcc.sh under cygwin: libffi.nu compiles the
  # x86_64 Windows sources itself, as libffi-8.dll, the name CPython's PCbuild links
  // lib.on msvc {
    platforms.cpu = [ "x86_64" ];
    phases = [ "libffi.msvc" ];
  }
)
