{ package, platform }:
let
  windows = platform.os == "windows";
in
package {
  name = "patch";
  uses = [ "autotools" ];
  # mingw: gnulib's DIR wrapper reached the C runtime's rewinddir
  patches = [ ./mingw-rewinddir.patch ];
  # and the POSIX bits gnulib leaves to the system (mingw/compat.h), at make time only: in
  # configure's probes the header's definitions would answer for the system's
  autotools.makeFlags =
    if windows then [ "CPPFLAGS=-include ${./mingw/compat.h} -I${./mingw}" ] else [ ];
  bootstrapTools = true;
  tests.run = false; # ed
}
