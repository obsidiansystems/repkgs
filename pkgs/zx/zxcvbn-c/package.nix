# password strength estimation, a C port of Dropbox's zxcvbn
{ package }:
package {
  name = "zxcvbn-c";
  # upstream has a makefile for gcc-like toolchains; one CMake build serves MSVC too
  patches = [ ./cmake.patch ];
  uses = [ "cmake" ];
  cmake.root = "repkgs";
  tests.run = false; # the test programs are the makefile's
}
