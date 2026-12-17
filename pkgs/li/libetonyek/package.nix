# imports Apple Keynote, Pages and Numbers documents
{ package, pkgs, buildPkgs }:
package {
  name = "libetonyek";
  uses = [ "autotools" ];
  patches = [ ./mdds-3.patch ];
  autotools.flags = [
    "--disable-werror"
    "--without-docs"
    "--disable-tests"
    "--with-mdds=3.0"
  ];
  dependencies = [
    pkgs.librevenge
    pkgs.libxml2
    pkgs.zlib
    pkgs.boost
    pkgs.glm
    pkgs.mdds
    pkgs.liblangtag
  ];
  buildDependencies = [
    buildPkgs.gperf
  ];
}
