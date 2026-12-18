# imports Zoner Callisto/Draw documents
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
    name = "libzmf";
    uses = [ (if msvc then "cmake" else "autotools") ];
    patches = on msvc [ ./cmake.patch ];
    dependencies = [
      pkgs.librevenge
      pkgs.icu
      pkgs.boost
      pkgs.libpng
      pkgs.zlib
    ];
  }
  // (
    if msvc then
      { cmake.root = "repkgs"; }
    else
      {
        autotools.flags = [
          "--disable-werror"
          "--without-docs"
          "--disable-tests"
        ];
      }
  )
)
