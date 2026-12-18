# IETF BCP 47 language tags, with the IANA subtag registry
{
  package,
  pkgs,
  platform,
  on,
}:
let
  # configure and libtool know no MSVC: there, the library and data through cmake.patch
  msvc = platform.abi == "msvc";
in
package (
  {
    name = "liblangtag";
    uses = [ (if msvc then "cmake" else "autotools") ];
    patches = [ ./relocatable.patch ] ++ on msvc [
      ./cmake.patch
      ./win32-atomic.patch
    ];
    dependencies = [ pkgs.libxml2 ];
  }
  // (
    if msvc then
      { cmake.root = "repkgs"; }
    else
      {
        autotools.flags = [
          "--disable-introspection"
          "--disable-modules"
        ];
      }
  )
)
