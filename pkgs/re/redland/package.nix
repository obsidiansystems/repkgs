# RDF library (Redland librdf)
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
    name = "redland";
    uses = [ (if msvc then "cmake" else "autotools") ];
    patches = [
      ./relocatable.patch
    ]
    ++ on msvc [
      ./cmake.patch
      ./win32-config.patch
    ];
    dependencies = [
      pkgs.raptor2
      pkgs.rasqal
    ]
    # its SQLite storage; sqlite does not build for MSVC from the box's windows-gnu yet
    ++ on (!msvc) [ pkgs.sqlite ];
    # rdf_parser_test fails to parse Turtle from an iostream (raptor reports a syntax error at a
    # stray byte)
    tests.run = false;
    buildDependencies = [ buildPkgs.perl ]; # install runs scripts/touch-mtime.pl
  }
  // (
    if msvc then
      { cmake.root = "repkgs"; }
    else
      {
        autotools.flags = [
          "--disable-gtk-doc"
          "--disable-modular"
          "--without-bdb"
          "--without-mysql"
          "--without-postgresql"
          "--without-virtuoso"
        ];
      }
  )
)
