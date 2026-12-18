{ package }:
package {
  name = "patch";
  uses = [ "autotools" ];
  patches = [
    # mingw: gnulib's DIR wrapper reached the C runtime's rewinddir, and SIZE_MAX an idx_t
    ./mingw-backupfile.patch
    # and the POSIX bits neither patch nor gnulib supplies there
    ./mingw-posix.patch
  ];
  bootstrapTools = true;
  tests.run = false; # ed
}
