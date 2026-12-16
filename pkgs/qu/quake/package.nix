# bin/quake: chocolate-quake with LibreQuake's data, nothing else to set up
{ package, pkgs }:
package {
  name = "quake";
  inherit (pkgs.librequake) version;
  source = ./.; # nothing to build: the launcher is all there is
  dependencies = [
    pkgs.chocolate-quake
    pkgs.librequake
  ];
  phases = [
    {
      name = "launcher";
      run = ''
        let engine = (dep-root chocolate-quake "the engine")
        let data = (dep-root librequake "the game data")
        write-launcher quake $"($engine)/bin/chocolate-quake($c.platform.ext.exe)" [-basedir $"($data)/share/quake"]
      '';
    }
  ];
  tests.version = false; # no --version: it starts the game
}
