# nix-installer: nix-<version>-x86_64.msi, a per-machine Windows Installer package of a bootstrap
# Nix: Nix's executables and every DLL they load, side by side in a flat
# `C:\Program Files\Nix\bin`, and nothing else. No PATH entry, no nix.conf, no custom actions:
# whatever bootstraps a machine calls `C:\Program Files\Nix\bin\nix.exe` by its full path, and the
# store (`C:\ProgramData\nix\store`) starts empty. Built with mkmsi, from Windows' own msi.dll and
# cabinet.dll
{
  package,
  pkgs,
  buildPkgs,
}:
let
  inherit (pkgs) nix;
in
package {
  name = "nix-installer";
  inherit (nix) version;
  source = ./src;
  platforms.os = [ "windows" ];
  platforms.cross = false;
  buildDependencies = [ buildPkgs.mkmsi ];
  env = {
    INSTALLER_NIX = "${nix}";
    # its own UpgradeCode, for ever: a later build finds and replaces an installed one by it
    INSTALLER_UPGRADE_CODE = "{22A6D101-E10E-4943-8F3F-44F3217A30B1}";
  };
  # installer.nu flattens Nix's executables and DLLs into one directory, then runs mkmsi
  phases = [
    {
      name = "build";
      run = ''
        x $nu.current-exe --no-config-file $"($c.src)/installer.nu" $c.out ${nix.version}
      '';
    }
  ];
  tests.version = false;
}
