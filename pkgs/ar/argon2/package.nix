# the Argon2 password hash, reference implementation
{ package }:
package {
  name = "argon2";
  # upstream has a Makefile and Visual Studio projects; one CMake build serves both
  patches = [ ./cmake.patch ];
  uses = [ "cmake" ];
  tests.version = false; # bin/argon2 has no --version
}
