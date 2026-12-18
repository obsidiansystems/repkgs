# imports Adobe PageMaker documents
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
    name = "libpagemaker";
    uses = [ (if msvc then "cmake" else "autotools") ];
    patches = [ ./includes.patch ] ++ on msvc [ ./cmake.patch ];
    dependencies = [
      pkgs.librevenge
      pkgs.boost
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
