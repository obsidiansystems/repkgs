# numbers to number names in many languages
{
  package,
  platform,
  on,
}:
let
  # configure and libtool know no MSVC: there, the library and data through cmake.patch
  msvc = platform.abi == "msvc";
in
package (
  {
    name = "libnumbertext";
    uses = [ (if msvc then "cmake" else "autotools") ];
    patches = [ ./relocatable.patch ] ++ on msvc [ ./cmake.patch ];
    # its tests run the libtool wrapper, which finds no `spellout` beside it on Windows
    tests.run = platform.os != "windows";
  }
  // (if msvc then { cmake.root = "repkgs"; } else { })
)
