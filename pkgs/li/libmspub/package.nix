# imports Microsoft Publisher documents
{
  package,
  pkgs,
  platform,
  on,
}:
let
  # configure and libtool know no MSVC: there, the library through cmake.patch
  msvc = platform.abi == "msvc";
in
package (
  {
    name = "libmspub";
    uses = [ (if msvc then "cmake" else "autotools") ];
    patches = [ ./stdint.patch ] ++ on msvc [ ./cmake.patch ];
    dependencies = [
      pkgs.librevenge
      pkgs.icu
      pkgs.zlib
      pkgs.boost
    ];
  }
  // (
    if msvc then
      { cmake.root = "repkgs"; }
    else
      {
        autotools.flags = [
          # it calls icu-uc too, which icu-i18n.pc requires only privately
          "ICU_LIBS=-licui18n -licuuc"
          "--disable-werror"
          "--without-docs"
        ];
      }
  )
)
