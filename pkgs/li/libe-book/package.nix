# imports e-book formats (FictionBook2, PalmDoc, eReader, Plucker and others)
{ package, pkgs, buildPkgs }:
package {
  name = "libe-book";
  uses = [ "autotools" ];
  autotools.flags = [
    # it calls icu-uc too, which icu-i18n.pc requires only privately
    "ICU_LIBS=-licui18n -licuuc"
    "--disable-werror"
    "--without-docs"
    "--disable-tests"
  ];
  dependencies = [
    pkgs.librevenge
    pkgs.libxml2
    pkgs.icu
    pkgs.zlib
    pkgs.boost
    pkgs.liblangtag
  ];
  buildDependencies = [
    buildPkgs.gperf
  ];
}
