{ package, ... }:
package {
  name = "sshpass";
  uses = [ "autotools" ];
  tests.version = "sshpass -V"; # no --version
}
