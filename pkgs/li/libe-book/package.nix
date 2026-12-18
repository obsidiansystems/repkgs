# imports e-book formats (FictionBook2, PalmDoc, eReader, Plucker and others)
{
  package,
  pkgs,
  buildPkgs,
  platform,
  on,
}:
let
  # configure and libtool know no MSVC: there, the library through cmake.patch
  msvc = platform.abi == "msvc";
in
package (
  {
    name = "libe-book";
    uses = [ (if msvc then "cmake" else "autotools") ];
    patches = on msvc [ ./cmake.patch ];
    dependencies = [
      pkgs.librevenge
      pkgs.libxml2
      pkgs.icu
      pkgs.zlib
      pkgs.boost
      pkgs.liblangtag
    ];
    buildDependencies = [
      buildPkgs.gperf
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
          "--disable-tests"
        ];
      }
  )
)
