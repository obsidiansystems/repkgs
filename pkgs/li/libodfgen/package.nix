# generates ODF documents from librevenge's interfaces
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
    name = "libodfgen";
    uses = [ (if msvc then "cmake" else "autotools") ];
    patches = [ ./missing-include.patch ] ++ on msvc [ ./cmake.patch ];
    dependencies = [
      pkgs.librevenge
      pkgs.libxml2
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
        ];
      }
  )
)
