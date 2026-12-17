{ package, platform }:
let
  windows = platform.os == "windows";
in
package {
  name = "patch";
  uses = [ "autotools" ];
  # mingw: gnulib's DIR wrapper reached the C runtime's rewinddir
  patches = [ ./mingw-rewinddir.patch ];
  # and the POSIX bits gnulib leaves to the system (mingw/compat.h)
  autotools.flags =
    if windows then [ "CFLAGS=-O2 -include ${./mingw/compat.h} -I${./mingw}" ] else [ ];
  bootstrapTools = true;
  tests.run = false; # ed
}
