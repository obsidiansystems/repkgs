{ package, pkgs, ... }:
package {
  name = "socat";
  uses = [ "autotools" ];
  autotools.outOfTree = false; # `make install` looks for socat-chain.sh etc. in the build dir
  dependencies = [ pkgs.openssl ];
  # no `make check`: its suite is test.sh, long and wanting the network
  tests.run = false;
  tests.version = "socat -V"; # no --version
}
