# spell checker and morphological analyser library
{
  package,
  platform,
  on,
}:
let
  # configure and libtool know no MSVC: there, the library alone through cmake.patch
  msvc = platform.abi == "msvc";
in
package (
  {
    name = "hunspell";
    uses = [ (if msvc then "cmake" else "autotools") ];
    patches = [ ./relocatable.patch ] ++ on msvc [ ./cmake.patch ];
  }
  // (
    if msvc then
      { cmake.root = "repkgs"; }
    else
      {
        autotools.flags = [
          "--disable-nls"
          "--without-ui"
          "--without-readline"
        ];
      }
  )
)
