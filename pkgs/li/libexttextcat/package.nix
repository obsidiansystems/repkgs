# language guessing by n-gram text categorization, with its fingerprints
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
    name = "libexttextcat";
    uses = [ (if msvc then "cmake" else "autotools") ];
    patches = on msvc [ ./cmake.patch ];
  }
  // (if msvc then { cmake.root = "repkgs"; } else { })
)
