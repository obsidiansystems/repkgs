# RDF query library
{ package, pkgs }:
package {
  name = "rasqal";
  uses = [ "autotools" ];
  autotools.flags = [
    "--disable-gtk-doc"
    "--with-regex-library=posix"
    "--with-decimal=none"
    "--with-uuid-library=internal"
    "--with-digest-library=internal"
  ];
  dependencies = [
    pkgs.raptor2
  ];
  # the SPARQL suites cannot write their test plans (sparql-query-plan.ttl) and fail
  tests.run = false;
}
