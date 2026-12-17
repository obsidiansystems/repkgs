# thesaurus library
{ package, pkgs }:
package {
  name = "mythes";
  uses = [ "autotools" ];
  dependencies = [ pkgs.hunspell ];
}
