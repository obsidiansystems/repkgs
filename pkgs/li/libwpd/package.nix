# imports WordPerfect documents
{ package, pkgs }:
package {
  name = "libwpd";
  uses = [ "autotools" ];
  patches = [ ./include.patch ];
  autotools.flags = [
    "--disable-werror"
    "--without-docs"
  ];
  dependencies = [
    pkgs.librevenge
    pkgs.boost
  ];
}
