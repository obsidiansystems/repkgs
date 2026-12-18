# imports Adobe PageMaker documents
{ package, pkgs }:
package {
  name = "libpagemaker";
  uses = [ "autotools" ];
  patches = [ ./includes.patch ];
  autotools.flags = [
    "--disable-werror"
    "--without-docs"
  ];
  dependencies = [
    pkgs.librevenge
    pkgs.boost
  ];
}
