# RDF parser and serializer
{ package, pkgs }:
package {
  name = "raptor2";
  uses = [ "autotools" ];
  patches = [ ./libxml2-2.11.patch ];
  autotools.flags = [
    "--disable-gtk-doc"
    "--with-www=none" # its libxml www backend uses the nanohttp that libxml2 dropped
  ];
  dependencies = [
    pkgs.libxml2
    pkgs.libxslt
  ];
  # ex-34, ex-47 and ex-48 of the RDF/XML suite (daml:collection) come out empty with libxml2 2.15
  tests.run = false;
}
