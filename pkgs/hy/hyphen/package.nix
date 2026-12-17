# hyphenation library (TeX patterns), as used by OpenOffice-derived suites
{ package, buildPkgs }:
package {
  name = "hyphen";
  uses = [ "autotools" ];
  buildDependencies = [ buildPkgs.perl ]; # substrings.pl turns patterns into dictionaries
}
