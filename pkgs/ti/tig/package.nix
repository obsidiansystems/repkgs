{ package, pkgs }:
package {
  name = "tig";
  uses = [ "autotools" ];
  autotools.outOfTree = false; # a hand-written Makefile, no VPATH
  # the system tigrc next to the binary, not at the configured prefix
  patches = [ ./relocatable.patch ];
  # native Windows would need io.c's fork/execvp/waitpid/kill, select() on pipes, /dev/tty and
  # termios, and the job-control signals ported, plus regex from pcre2-posix
  platforms.posix = true;
  dependencies = [
    pkgs.ncurses
    pkgs.pcre2
  ];
  tests.run = false; # wants git and a tty
}
