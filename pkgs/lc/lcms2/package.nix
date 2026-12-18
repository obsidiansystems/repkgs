# Little CMS, colour management
{
  package,
  pkgs,
  platform,
  lib,
}:
let
  msvc = platform.abi == "msvc";
in
package (
  {
    name = "lcms2";
    uses = [ "meson" ];
    dependencies = [
      pkgs.libjpeg-turbo
      pkgs.libtiff
    ];
  }
  // lib.on msvc {
    patches = [ ./msvc-abi-no-rc.patch ];
    # the DLL CRT, as CMake builds use: meson leaves clang's default, the static one, and FILE*
    # (cmsOpenProfileFromStream) would not cross the DLL boundary
    meson.defs = {
      c_args = "-fms-runtime-lib=dll";
      c_link_args = "-fms-runtime-lib=dll";
    };
  }
)
