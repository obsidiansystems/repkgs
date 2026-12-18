# base library of the document import libraries (libwpd and friends): the interfaces they generate into
{ package, pkgs }:
package {
  name = "librevenge";
  uses = [ "autotools" ];
  autotools.flags = [
    "--disable-werror"
    "--without-docs"
    "--disable-tests" # they want cppunit
  ];
  dependencies = [
    pkgs.boost
    pkgs.zlib
  ];
}
