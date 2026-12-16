# WinQuake 1.09's software renderer on SDL2: runs where there is no GPU and no OpenGL beyond
# Windows' own 1.1 (a VM, a cloud machine over RDP). Game data is separate: pkgs.librequake, and
# pkgs.quake starts the two together
{
  package,
  pkgs,
}:
package {
  name = "chocolate-quake";
  uses = [ "cmake" ];
  # music: CD tracks as Ogg Vorbis, FLAC or MP3, linked unconditionally
  dependencies = [
    pkgs.sdl2
    pkgs.sdl2-net
    pkgs.libvorbis
    pkgs.flac
    pkgs.libmad
  ];
  # upstream installs only under `UNIX AND NOT APPLE`
  phases.replace."cmake.install" = {
    name = "install";
    run = ''
      install-bins $"($c.build)/src" [$"chocolate-quake($c.platform.ext.exe)"]
    '';
  };
  tests.version = false; # no --version: it starts the game
}
