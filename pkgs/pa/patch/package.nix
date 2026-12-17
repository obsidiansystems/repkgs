{ package, platform }:
let
  windows = platform.os == "windows";
  # forward slashes: make hands the flags to a shell, which would eat backslashes
  slashed = p: builtins.replaceStrings [ "\\" ] [ "/" ] "${p}";
in
package {
  name = "patch";
  uses = [ "autotools" ];
  # mingw: gnulib's DIR wrapper reached the C runtime's rewinddir
  patches = [ ./mingw-rewinddir.patch ];
  # and the POSIX bits gnulib leaves to the system (mingw/compat.h), at make time only: in
  # configure's probes the header's definitions would answer for the system's
  autotools.makeFlags =
    if windows then [ "CPPFLAGS=-include ${slashed ./mingw/compat.h} -I${slashed ./mingw}" ] else [ ];
  bootstrapTools = true;
  tests.run = false; # ed
}
