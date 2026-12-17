# imports StarOffice documents
{ package, pkgs }:
package {
  name = "libstaroffice";
  uses = [ "autotools" ];
  autotools.flags = [
    "--disable-werror"
    "--without-docs"
  ];
  dependencies = [
    pkgs.librevenge
    pkgs.zlib
  ];
}
