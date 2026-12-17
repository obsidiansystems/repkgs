# the Argon2 password hash, reference implementation. Plain Makefile
{ package }:
package {
  name = "argon2";
  uses = [ "make" ];
  make.flags = [
    "CC=cc"
    "AR=llvm-ar"
    "LIBRARY_REL=lib"
    "OPTTARGET=none" # no -march=native
  ];
  make.testTarget = [ "test" ];
  tests.version = false; # bin/argon2 has no --version
}
