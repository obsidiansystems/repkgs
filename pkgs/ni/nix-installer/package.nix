# nix-installer: nix-<version>-x86_64.msi, a per-machine Windows Installer package of Nix. It
# installs the closure of nix, git and busybox-w32 into C:\ProgramData\nix\store as plain files,
# Nix's own nix.conf, and the default profile's bin on the machine PATH; then, as SYSTEM, the
# installed nix-store registers that closure (`--load-db`, as the Linux tarball's install script
# does with its `.reginfo`) and nix-env puts the three in the default profile. No daemon yet.
# Built with mkmsi, from Windows' own msi.dll and cabinet.dll
{
  package,
  pkgs,
  buildPkgs,
  lib,
}:
let
  inherit (pkgs) nix;
  # what the default profile gets: git fetches, and runs busybox-w32's sh for hooks and transports
  roots = [
    nix
    pkgs.git
    pkgs.busybox-w32
  ];
  # The closure with Nix's registration data (narHash, narSize, references), which `package`
  # does not offer: one derivation of its own whose output is the exportReferencesGraph list,
  # run by the same nu every package's builder is
  closure = derivation {
    name = "nix-installer-closure";
    inherit (nix) system builder;
    __structuredAttrs = true;
    __contentAddressed = true;
    outputHashMode = "recursive";
    outputHashAlgo = "sha256";
    exportReferencesGraph.closure = roots;
    args = [
      "--no-config-file"
      "-c"
      "let a = (open $env.NIX_ATTRS_JSON_FILE); $a.closure | sort-by path | to json | save $a.outputs.out"
    ];
  };
in
package {
  name = "nix-installer";
  inherit (nix) version;
  source = ./src;
  platforms.os = [ "windows" ];
  platforms.cross = false;
  buildDependencies = [ buildPkgs.mkmsi ];
  env = {
    INSTALLER_CLOSURE = "${closure}";
    # `;`-separated, not JSON: rewriting the resolved derivation's store paths undoes JSON's
    # escaping of their backslashes. Store paths hold no `;`
    INSTALLER_ROOTS = builtins.concatStringsSep ";" (map (p: "${p}") roots);
    # its own UpgradeCode, for ever: a later build finds and replaces an installed one by it
    INSTALLER_UPGRADE_CODE = "{22A6D101-E10E-4943-8F3F-44F3217A30B1}";
  };
  # installer.nu stages the registration and the install scripts, then runs mkmsi
  phases = [
    {
      name = "build";
      run = ''
        x $nu.current-exe --no-config-file $"($c.src)/installer.nu" $c.src $c.out ${nix.version}
      '';
    }
  ];
  tests.version = false;
}
