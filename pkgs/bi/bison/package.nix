{
  package,
  pkgs,
  buildPkgs,
  platform,
  on,
}:
package {
  name = "bison";
  uses = [ "autotools" ];
  bootstrapTools = true;
  buildDependencies = [ buildPkgs.m4 ];
  dependencies = [ pkgs.m4 ];
  # the launcher puts m4 on PATH. An absolute store path lands in config.h with backslashes
  autotools.flags = on (platform.os == "windows") [ "M4=m4" ];
  # gnulib's posix_spawn path makes inheritable pipes, so m4 gets the write end of its own
  # stdin and never sees EOF. The older path makes them O_NOINHERIT
  cc.cflags = on (platform.os == "windows") [ "-DSPAWN_PIPE_IMPL_AVOID_POSIX_SPAWN=1" ];
  # share/bison and locale via reloc.h. gnulib's --enable-relocatable keeps the configured
  # prefix in the binary to compute the new one from
  patches = [ ./relocatable.patch ] ++ on (platform.os == "windows") [ ./windows-m4-text.patch ];
  tests.separate = true;
  tests.dependencies = [ buildPkgs.perl ]; # autom4te
  # 764: the glr2.cc skeleton reads an uninitialized lookahead, which -ftrivial-auto-var-init
  # turns into a trap. Fixed after 3.8.2
  autotools.makeFlags = [ "TESTSUITEFLAGS=-j$(NIX_BUILD_CORES) 1-763 765-776" ];
  # a native build reruns tests/bison --help into doc/bison.help, then perl and makeinfo rebuild
  # the manual from it when it changed. On Windows it comes out empty, so the shipped one stays
  phases.after."autotools.configure" = on (platform.os == "windows" && !platform.cross) [
    {
      name = "keep-bison-help";
      run = "edit Makefile { str replace '$(top_srcdir)/doc/bison.help: src/bison$(EXEEXT)' '$(top_srcdir)/doc/bison.help:' }";
    }
  ];
  # the .yy.stamp rule touches into a directory only in-tree builds have
  phases.before."autotools.test" = [
    {
      name = "example-dirs";
      run = "mkdir examples/c++/glr";
    }
  ];
}
