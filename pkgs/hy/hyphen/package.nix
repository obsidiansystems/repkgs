# hyphenation library (TeX patterns), as used by OpenOffice-derived suites
{
  package,
  buildPkgs,
  platform,
  on,
}:
let
  # configure and libtool know no MSVC: there, the library alone through cmake.patch
  msvc = platform.abi == "msvc";
in
package (
  {
    name = "hyphen";
    uses = [ (if msvc then "cmake" else "autotools") ];
    patches = on msvc [ ./cmake.patch ];
    # substrings.pl turns the en_US patterns into a dictionary
    buildDependencies = on (!msvc) [ buildPkgs.perl ];
    # its tests run the libtool wrapper, which finds no `example` beside it on Windows
    tests.run = platform.os != "windows";
  }
  // (if msvc then { cmake.root = "repkgs"; } else { })
)
