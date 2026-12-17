{
  package,
  pkgs,
  platform,
  on,
}:
let
  # the DLL CRT, as CMake builds use: meson leaves clang's default, the static one, and FILE*
  # and malloc'd memory would not cross the DLL boundary
  msvcDllCrt = on (platform.abi == "msvc") {
    c_args = "-fms-runtime-lib=dll";
    c_link_args = "-fms-runtime-lib=dll";
  };
in
package {
  name = "freetype";
  uses = [ "meson" ];
  patches = on (platform.abi == "msvc") [ ./msvc-abi-no-rc.patch ];
  meson.defs = {
    zlib = "system";
    png = "enabled";
    bzip2 = "enabled";
    harfbuzz = "disabled";
    brotli = "disabled";
  }
  // msvcDllCrt;
  dependencies = [
    pkgs.zlib
    pkgs.libpng
    pkgs.bzip2
  ];
}
