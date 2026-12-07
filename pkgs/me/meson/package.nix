{
  package,
  pkgs,
  buildPkgs,
  platform,
  on,
}:
package {
  name = "meson";
  uses = [ "python" ];
  python.module = "mesonbuild";
  buildDependencies = [ buildPkgs.python-setuptools ];
  # bin/meson is `#!.../python3`: the interpreter is a run-time dependency, found via the launcher
  dependencies = [ pkgs.cpython ];
  patches = on (platform.os == "windows") [
    ./no-ctypes-arch.patch # the msvc cpython is built without _ctypes
    ./drive-relative-variable.patch
    ./windows-symlink-separator.patch
  ];
}
