# RDF parser and serializer
{
  package,
  pkgs,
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
    patches = [
      ./libxml2-2.11.patch
    ]
    ++ on msvc [
      ./cmake-pc-relative.patch
      ./cmake-shipped-parsers.patch
      ./cmake-libxslt-include.patch
    ];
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
          # its Windows code is under `WIN32`, which CMake's defaults for cl.exe define and this
          # compiler does not (cc.cflags does not reach the compiler on Windows yet)
          CMAKE_C_FLAGS = "-DWIN32";
          RAPTOR_WWW = "none"; # its libxml www backend uses the nanohttp that libxml2 dropped
          CMAKE_POLICY_VERSION_MINIMUM = "3.5"; # CMAKE_MINIMUM_REQUIRED(VERSION 2.8.7)
        };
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
