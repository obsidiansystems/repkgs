# Runs cargo's build graph as Nix derivations, one per crate compile (`cargo.dyndrv`,
# builder/systems/cargo.nu). Its helpers (build-wrap, env-wrap, target-env) are the builders of
# the derivations it writes, so they install beside it
{
  package,
  sources,
  fetch,
  buildPkgs,
  platform,
  on,
}:
let
  harmonia = "https://github.com/obsidiansystems/harmonia.git";
in
package {
  name = "cargo-dyndrv";
  uses = [ "cargo" ];
  cargo = {
    # it is what writes the per-crate derivations
    dyndrv = false;
    # harmonia's crates come from git, pinned by commit in Cargo.lock
    git.${harmonia} = sources.fetch "harmonia";
    deps = fetch.cargoVendor {
      source = sources.fetch "default";
      git = [ harmonia ];
    };
  }
  # like formatelf: no rust from source is needed to build it
  // on (platform.os == "linux") { tool = buildPkgs.rust-bootstrap; };
  tests.version = false; # no --version
  bin = [
    "cargo-dyndrv"
    "build-wrap"
    "env-wrap"
    "target-env"
  ];
}
