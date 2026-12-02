{ package, ... }:
package {
  name = "libtasn1";
  uses = [ "autotools" ];
  tests.version = "asn1Parser --version";
}
