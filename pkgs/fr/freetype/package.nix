{
  package,
  pkgs,
  platform,
  on,
}:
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
  };
  dependencies = [
    pkgs.zlib
    pkgs.libpng
    pkgs.bzip2
  ];
}
