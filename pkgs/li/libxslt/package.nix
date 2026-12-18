{
  package,
  pkgs,
  platform,
  lib,
}:
let
  msvc = platform.abi == "msvc";
  # a legacy sh fragment of absolute -L/-I paths; pkg-config and xslt-config carry the same
  dropXsltConf = {
    name = "drop-xsltconf";
    run = "rm $\"($c.out)/lib/xsltConf.sh\"";
  };
in
package (
  {
    name = "libxslt";
    uses = [ (if msvc then "cmake" else "autotools") ];
    dependencies = [ pkgs.libxml2 ];
  }
  // lib.on (!msvc) {
    autotools.flags = [
      "--without-python"
      # EXSLT's crypto functions would take libgcrypt
      "--without-crypto"
    ];
    phases.after."autotools.install" = [ dropXsltConf ];
  }
  # configure and libtool do not know the msvc ABI, the CMake build does
  // lib.on msvc {
    patches = [ ./msvc-abi-win32config.patch ];
    cmake.defs = {
      LIBXSLT_WITH_PYTHON = false;
      LIBXSLT_WITH_CRYPTO = false;
    };
    phases.after."cmake.install" = [
      dropXsltConf
      # the CMake build names the import libraries libxslt.lib and libexslt.lib for MSVC, but its
      # .pc files say -lxslt and -lexslt
      {
        name = "msvc-pc-libs";
        run = ''
          for f in (glob $"($c.out)/lib/pkgconfig/*.pc") {
            open --raw $f | str replace -a -r '-l(e?xslt)\b' '-llib$1' | save -f $f
          }
        '';
      }
    ];
  }
)
