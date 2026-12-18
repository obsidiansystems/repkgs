# base library of the document import libraries (libwpd and friends): the interfaces they generate into
{
  package,
  pkgs,
  platform,
  on,
}:
let
  # configure and libtool know no MSVC: there, the three libraries through cmake.patch
  msvc = platform.abi == "msvc";
in
package (
  {
    name = "librevenge";
    uses = [ (if msvc then "cmake" else "autotools") ];
    patches = on msvc [
      ./cmake.patch
      ./win32-stat.patch
    ];
    dependencies = [
      pkgs.boost
      pkgs.zlib
    ];
  }
  // (
    if msvc then
      {
        cmake.root = "repkgs";
        tests.run = false; # the CMake build has none
      }
    else
      {
        autotools.flags = [
          "--disable-werror"
          "--without-docs"
          "--disable-tests" # they want cppunit
        ];
      }
  )
)
