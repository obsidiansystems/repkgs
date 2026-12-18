# RDF query library
{
  package,
  pkgs,
  platform,
  on,
}:
let
  # configure and libtool know no MSVC: there, the library through cmake.patch
  msvc = platform.abi == "msvc";
in
package (
  {
    name = "rasqal";
    uses = [ (if msvc then "cmake" else "autotools") ];
    patches = on msvc [
      ./cmake.patch
      ./win32-config-ucrt.patch
      ./win32-ntriples-config.patch
      ./regex-none.patch
    ];
    dependencies = [
      pkgs.raptor2
    ]
    # upstream's Windows configuration header has the XML Schema datatypes from libxml2
    ++ on msvc [ pkgs.libxml2 ];
    # the SPARQL suites cannot write their test plans (sparql-query-plan.ttl) and fail
    tests.run = false;
  }
  // (
    if msvc then
      { cmake.root = "repkgs"; }
    else
      {
        autotools.flags = [
          "--disable-gtk-doc"
          "--with-regex-library=posix"
          "--with-decimal=none"
          "--with-uuid-library=internal"
          "--with-digest-library=internal"
        ];
      }
  )
)
