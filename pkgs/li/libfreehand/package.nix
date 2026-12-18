# imports Aldus/Macromedia FreeHand drawings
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
    name = "libfreehand";
    uses = [ (if msvc then "cmake" else "autotools") ];
    patches = on msvc [ ./cmake.patch ];
    dependencies = [
      pkgs.librevenge
      pkgs.boost
      pkgs.icu
      pkgs.lcms2
      pkgs.zlib
    ];
    buildDependencies = [
      buildPkgs.gperf
      buildPkgs.perl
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
