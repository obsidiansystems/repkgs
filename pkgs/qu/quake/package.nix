# bin/quake: chocolate-quake with LibreQuake's data, nothing else to set up
{ package, pkgs }:
package {
  name = "quake";
  inherit (pkgs.librequake) version;
  source = ./.; # nothing to build: the launcher is all there is
  # The two are named in the phase, not `dependencies`: a dependency's DLL dirs would make
  # builder/pe.nu wrap bin/quake.exe, itself a launcher, in a second one, overwriting its record.
  # Single-quoted for nu, which reads a Windows store path's backslashes as escapes otherwise
  phases = [
    {
      name = "launcher";
      run = ''
        write-launcher quake $'${pkgs.chocolate-quake}/bin/chocolate-quake($c.platform.ext.exe)' [-basedir '${pkgs.librequake}/share/quake']
      '';
    }
  ];
  tests.version = false; # no --version: it starts the game
}
