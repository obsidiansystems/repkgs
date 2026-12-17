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
  # music as Ogg Vorbis (and WAV) only, what LibreQuake ships. Upstream links FLAC and MP3
  # decoders unconditionally; libFLAC's source tarball holds a test file named `Prøve.flac`,
  # which Nix on Windows cannot store yet
  patches = [
    ./vorbis-only.patch
    # what the game writes (config, saves, demos, screenshots) in a per-user directory, over the
    # installed one: %APPDATA%\chocolate-quake on Windows, or `-userdir <path>`; the store is
    # read-only
    ./userdir.patch
  ];
  dependencies = [
    pkgs.sdl2
    pkgs.sdl2-net
    pkgs.libvorbis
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
