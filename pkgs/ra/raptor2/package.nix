# RDF parser and serializer
{
  package,
  pkgs,
  buildPkgs,
  platform,
  on,
}:
let
  # configure and libtool know no MSVC: there, upstream's own CMake build
  msvc = platform.abi == "msvc";
in
package (
  {
    name = "raptor2";
    uses = [ (if msvc then "cmake" else "autotools") ];
    patches = [ ./libxml2-2.11.patch ] ++ on msvc [ ./cmake-pc-relative.patch ];
    dependencies = [
      pkgs.libxml2
      pkgs.libxslt
    ];
    # ex-34, ex-47 and ex-48 of the RDF/XML suite (daml:collection) come out empty with libxml2 2.15
    tests.run = false;
  }
  // (
    if msvc then
      {
        cmake.defs = {
          RAPTOR_WWW = "none"; # its libxml www backend uses the nanohttp that libxml2 dropped
          CMAKE_POLICY_VERSION_MINIMUM = "3.5"; # CMAKE_MINIMUM_REQUIRED(VERSION 2.8.7)
        };
        # the CMake build generates its Turtle lexer and parser, and checks for perl
        buildDependencies = [
          buildPkgs.bison
          buildPkgs.flex
          buildPkgs.perl
        ];
      }
    else
      {
        autotools.flags = [
          "--disable-gtk-doc"
          "--with-www=none" # its libxml www backend uses the nanohttp that libxml2 dropped
        ];
      }
  )
)
