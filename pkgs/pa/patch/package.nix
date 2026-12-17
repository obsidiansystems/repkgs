{ package }:
package {
  name = "patch";
  uses = [ "autotools" ];
  # mingw: gnulib's DIR wrapper reached the C runtime's rewinddir
  patches = [ ./mingw-rewinddir.patch ];
  bootstrapTools = true;
  tests.run = false; # ed
}
