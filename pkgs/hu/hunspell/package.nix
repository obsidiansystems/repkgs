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
    # tests/test.sh is bash (`shopt`, arrays), and busybox-w32 runs it with its ash
    tests.run = platform.os != "windows";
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
