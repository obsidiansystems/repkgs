{
  package,
  pkgs,
  sources,
  platform,
  toolchain,
  on,
}:
let
  windowsNative = platform.os == "windows" && !platform.cross;
in
if windowsNative then
  # upstream's MinGW build, win32/GNUmakefile, whose recipes are cmd.exe's
  package {
    name = "perl";
    uses = [ "make" ];
    patches = [ ./win32-llvm.patch ];
    make.root = "win32";
    make.configureScript = "no-such-configure"; # win32/configure is a directory
    make.flags = [
      "-f"
      "GNUmakefile"
      "CCTYPE=GCC"
      # config_sh.PL picks `long long` for 64-bit IVs only for a cc named gcc
      "CC=gcc"
      "LINK32=gcc"
      # perllib.c is C++. Upstream links with g++, which clang++ cannot be here: it compiles the
      # .c of the build's tools as C++
      "LIBC=-lc++"
      "LIB32=llvm-ar rc"
      "IMPLIB=dlltool"
      "RSC=windres"
      "INST_TOP=$(subst /,\\,$(out))"
      # MakeMaker drops a -l it does not find in CCHOME's lib (Win32's -luserenv)
      "CCHOME=${toolchain.sysroot}"
      "SKIP_CCHOME_CHECK=1"
      "PLMAKE=make"
      # mingw-w64 hides finite, jn and yn (POSIX.xs) under strict C99, and clang rejects implicit
      # declarations
      "EXTRACFLAGS=-std=gnu99"
      # perllib.c is C++, where gcc ignores a C -std and clang rejects it
      "CXX_FLAG=-xc++ -std=gnu++17"
      # with -j16, core objects compiled against a config.h without IVTYPE and failed
      "-j1"
    ];
    # the Windows CRT has no C.UTF-8 locale, and perl warns on every start
    env.LC_ALL = "C";
    phases.replace."make.build" = "perl.windows-build";
    phases.replace."make.install" = "perl.windows-install";
    make.buildTarget = [ "all" ];
    make.installTarget = [ "installbare" ];
    tests.run = false;
  }
else
package {
  # perl-cross has no win32 configuration
  platforms.posix = true;
  name = "perl";
  dependencies = [ pkgs.zlib ];
  uses = [ "autotools" ];
  bootstrapTools = true;
  autotools.outOfTree = false;
  phases.replace."autotools.configure" = "perl.configure";
  phases.after."autotools.install" = "perl.scrub";
  env = on platform.cross {
    PERL_CROSS = "${sources.fetch "cross"}";
    PERL_CROSS_PATCH = "${./upstream-cross-darwin.patch}";
    PERL_SYSROOT = "${toolchain.sysroot}";
    # under perl-cross MakeMaker's fixin sees "env perl", not "perl", and resolves env on PATH
    PERL_MM_SHEBANG = "relocatable";
  };
  tests.run = false; # hours; t/ wants a hostname, /etc/protocols, ...
}
