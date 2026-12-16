{ package, pkgs }:
package {
  name = "sdl2-net";
  uses = [ "cmake" ];
  cmake.defs = {
    SDL2NET_SAMPLES = false;
  };
  dependencies = [ pkgs.sdl2 ];
  tests.version = false; # a library
}
