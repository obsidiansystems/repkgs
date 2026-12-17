# generates EPUB documents from librevenge's interfaces
{ package, pkgs }:
package {
  name = "libepubgen";
  uses = [ "autotools" ];
  autotools.flags = [
    "--disable-werror"
    "--without-docs"
    "--disable-tests"
  ];
  dependencies = [
    pkgs.librevenge
    pkgs.libxml2
    pkgs.boost
  ];
}
