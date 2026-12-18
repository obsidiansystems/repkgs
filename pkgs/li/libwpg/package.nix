# imports WordPerfect Graphics
{ package, pkgs }:
package {
  name = "libwpg";
  uses = [ "autotools" ];
  autotools.flags = [
    "--disable-werror"
    "--without-docs"
  ];
  dependencies = [
    pkgs.librevenge
    pkgs.boost
    pkgs.libwpd
  ];
}
