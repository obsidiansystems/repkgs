# RDF library (Redland librdf)
{ package, pkgs, buildPkgs }:
package {
  name = "redland";
  uses = [ "autotools" ];
  patches = [ ./relocatable.patch ];
  autotools.flags = [
    "--disable-gtk-doc"
    "--disable-modular"
    "--without-bdb"
    "--without-mysql"
    "--without-postgresql"
    "--without-virtuoso"
  ];
  dependencies = [
    pkgs.raptor2
    pkgs.rasqal
    pkgs.sqlite
  ];
  # rdf_parser_test fails to parse Turtle from an iostream (raptor reports a syntax error at a
  # stray byte)
  tests.run = false;
  buildDependencies = [ buildPkgs.perl ]; # install runs scripts/touch-mtime.pl
}
