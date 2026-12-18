# cargo.dyndrv: the build as one derivation per crate compile (a library with a build script and
# the binary using it), whose outputs the package collects
{ package, buildPkgs }:
package {
  name = "test-cargo-dyndrv";
  version = "0.1.0";
  source = ./src;
  uses = [ "cargo" ];
  cargo = {
    dyndrv = true;
    deps = null; # no third-party crates
    # no rust from source needed
    tool = buildPkgs.rust-bootstrap;
  };
  tests.version = "test-cargo-dyndrv 0.1.0 greet";
}
