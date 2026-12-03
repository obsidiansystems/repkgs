# iconv for the libc without one. Elsewhere its iconv.h would shadow libc's
{
  package,
  platform,
  on,
}:
package {
  name = "libiconv";
  uses = [ "autotools" ];
  platforms.os = [ "windows" ];
  # libtool's probe finds no `ld` on a Windows build machine, whose seed names lld only ld.lld.
  # It only asks whether it is GNU-like, which lld says it is; linking goes through cc
  autotools.flags = on (!platform.cross) [ "LD=ld.lld" ];
  # make check links its test programs with libtool, which on a Windows build machine has no
  # MSYS or Cygwin path conversion for uninstalled programs and links them without the library
  tests.run = platform.cross;
}
