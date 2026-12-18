{
  package,
  pkgs,
  platform,
  lib,
  on,
}:
let
  msvc = platform.abi == "msvc";
in
package (
  {
    name = "sqlite";
    dependencies = [ pkgs.zlib ];
    tests.run = false; # needs tcl
  }
  // lib.on (!msvc) {
    uses = [ "make" ]; # autosetup, not autoconf
    # what distributions ship and dependents test for (dbmate: fts5, nodejs: session, column-metadata)
    make.configureFlags = [
      "--enable-all"
      "--enable-column-metadata"
      # autosetup takes the shared library suffix from --host, else from the build machine
      "--host=${platform.gnuTriple}"
      # config.guess knows no Windows_NT, the uname a native Windows build machine answers
      "--build=${platform.buildTriple}"
    ];
    # upstream leaves the soname to the packager (main.mk LDFLAGS.libsqlite3.soname);
    # without one every DT_NEEDED naming libsqlite3.so keeps its absolute build-time path
    make.flags = on (platform.os == "linux") [
      "LDFLAGS.libsqlite3.soname=-Wl,-soname,libsqlite3.so.0"
    ];
  }
  # autosetup wants a build-machine compiler for its jimsh and the tree tclsh for the
  # amalgamation; Makefile.msc is nmake's. The amalgamation, compiled by msvc.nu
  // lib.on msvc {
    source = "amalgamation";
    phases = [ "msvc.build" ];
  }
)
