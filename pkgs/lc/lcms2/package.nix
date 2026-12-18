# Little CMS, colour management
{ package, pkgs }:
package {
  name = "lcms2";
  uses = [ "meson" ];
  dependencies = [
    pkgs.libjpeg-turbo
    pkgs.libtiff
  ];
}
