{ package }:
package {
  name = "sdl2";
  uses = [ "cmake" ];
  cmake.defs = {
    SDL_STATIC = false;
    SDL_TEST = false;
  };
  tests.version = false; # a library
}
