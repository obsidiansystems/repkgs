# imports Apple Keynote, Pages and Numbers documents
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
    name = "libetonyek";
    uses = [ (if msvc then "cmake" else "autotools") ];
    patches = [ ./mdds-3.patch ] ++ on msvc [ ./cmake.patch ];
    dependencies = [
      pkgs.librevenge
      pkgs.libxml2
      pkgs.zlib
      pkgs.boost
      pkgs.glm
      pkgs.mdds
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
          "--disable-werror"
          "--without-docs"
          "--disable-tests"
          "--with-mdds=3.0"
        ];
      }
  )
)
