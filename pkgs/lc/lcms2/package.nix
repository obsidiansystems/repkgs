# Little CMS, colour management
{
  package,
  pkgs,
  platform,
  on,
}:
package {
  name = "lcms2";
  uses = [ "meson" ];
  patches = on (platform.abi == "msvc") [ ./msvc-abi-no-rc.patch ];
  dependencies = [
    pkgs.libjpeg-turbo
    pkgs.libtiff
  ];
}
