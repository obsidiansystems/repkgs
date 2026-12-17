# numbers to number names in many languages
{ package }:
package {
  name = "libnumbertext";
  uses = [ "autotools" ];
  patches = [ ./relocatable.patch ];
}
