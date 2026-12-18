# generates ODF documents from librevenge's interfaces
{ package, pkgs }:
package {
  name = "libodfgen";
  uses = [ "autotools" ];
  patches = [ ./missing-include.patch ];
  autotools.flags = [
    "--disable-werror"
    "--without-docs"
  ];
  dependencies = [
    pkgs.librevenge
    pkgs.libxml2
  ];
}
