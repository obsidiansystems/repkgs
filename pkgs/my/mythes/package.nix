# thesaurus library
{
  package,
  pkgs,
  platform,
  on,
}:
let
  # configure and libtool know no MSVC: there, the library alone through cmake.patch
  msvc = platform.abi == "msvc";
in
package (
  {
    name = "mythes";
    uses = [ (if msvc then "cmake" else "autotools") ];
    patches = on msvc [ ./cmake.patch ];
    # its example program, which the CMake build leaves out
    dependencies = on (!msvc) [ pkgs.hunspell ];
  }
  // (if msvc then { cmake.root = "repkgs"; } else { })
)
