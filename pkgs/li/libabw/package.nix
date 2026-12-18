# imports AbiWord documents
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
    name = "libabw";
    uses = [ (if msvc then "cmake" else "autotools") ];
    patches = on msvc [ ./cmake.patch ];
    dependencies = [
      pkgs.librevenge
      pkgs.libxml2
      pkgs.zlib
      pkgs.boost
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
        ];
      }
  )
)
