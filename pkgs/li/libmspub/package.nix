# imports Microsoft Publisher documents
{ package, pkgs }:
package {
  name = "libmspub";
  uses = [ "autotools" ];
  patches = [ ./stdint.patch ];
  autotools.flags = [
    # it calls icu-uc too, which icu-i18n.pc requires only privately
    "ICU_LIBS=-licui18n -licuuc"
    "--disable-werror"
    "--without-docs"
  ];
  dependencies = [
    pkgs.librevenge
    pkgs.icu
    pkgs.zlib
    pkgs.boost
  ];
}
