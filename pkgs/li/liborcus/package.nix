# import filters for spreadsheet documents, without its own spreadsheet model
{
  package,
  pkgs,
  platform,
  on,
}:
let
  # configure and libtool know no MSVC: there, the libraries through cmake.patch
  msvc = platform.abi == "msvc";
in
package (
  {
    name = "liborcus";
    uses = [ (if msvc then "cmake" else "autotools") ];
    patches = on msvc [ ./cmake.patch ];
    dependencies = [
      pkgs.boost
      pkgs.zlib
      pkgs.mdds
    ]
    # boost_iostreams' CMake package looks for the compressors it was built with
    ++ on msvc [
      pkgs.bzip2
      pkgs.zstd
    ];
  }
  // (
    if msvc then
      { cmake.root = "repkgs"; }
    else
      {
        autotools.flags = [
          "--disable-spreadsheet-model"
          "--disable-python"
          "--disable-werror"
        ];
        # its boost.m4 tries the compiler's default path only after `cd ""` fails under sh, so it
        # never finds the headers unless told where boost is
        phases.replace."autotools.configure" = {
          name = "configure";
          run = ''
            $env.BOOST_ROOT = ($c.deps | where name == boost | get 0.root)
            autotools configure
          '';
        };
      }
  )
)
