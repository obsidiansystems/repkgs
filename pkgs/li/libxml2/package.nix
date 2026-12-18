{
  package,
  pkgs,
  platform,
  lib,
  on,
}:
let
  msvc = platform.abi == "msvc";
in
package (
  {
    name = "libxml2";
    uses = [ (if msvc then "cmake" else "autotools") ];
    dependencies = [
      pkgs.zlib
    ]
    ++ on (!msvc) [ pkgs.xz ]
    ++ on (platform.os == "windows" && !msvc) [ pkgs.libiconv ];
  }
  // lib.on (!msvc) {
    autotools.flags = [ "--sysconfdir=/etc" ]; # the machine's XML/SGML catalogs
  }
  # configure and libtool do not know the msvc ABI, the CMake build does. Without iconv, which
  # the set has only as an autotools package: the encodings libxml2 knows itself (UTF-8/16,
  # Latin-1, ASCII, ISO-8859-x). zlib is opt-in there
  // lib.on msvc {
    cmake.defs = {
      LIBXML2_WITH_ICONV = false;
      LIBXML2_WITH_ZLIB = true;
      LIBXML2_WITH_PYTHON = false;
      # the default catalogs, as --sysconfdir=/etc does above, rather than the prefix's
      CMAKE_INSTALL_SYSCONFDIR = "/etc";
    };
    # the CMake build names the import library libxml2.lib for MSVC, but its .pc says -lxml2
    phases.after."cmake.install" = [
      {
        name = "msvc-pc-libs";
        run = ''
          for f in (glob $"($c.out)/lib/pkgconfig/*.pc") {
            open --raw $f | str replace -a -r '-lxml2\b' '-llibxml2' | save -f $f
          }
        '';
      }
    ];
  }
)
