# password strength estimation, a C port of Dropbox's zxcvbn. Plain Makefile
{ package }:
package {
  name = "zxcvbn-c";
  uses = [ "make" ];
  make.flags = [
    "CC=cc"
    "CXX=c++"
    "AR=llvm-ar"
    "LIBDIR=$(PREFIX)/lib" # not lib64
  ];
  make.testTarget = [ "test" ];
}
