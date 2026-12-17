{
  package,
  pkgs,
  buildPkgs,
  platform,
  lib,
}:
package {
  name = "python-pytest";
  uses = [ "python" ];
  python.module = "pytest";
  buildDependencies = [
    buildPkgs.python-setuptools
    buildPkgs.python-setuptools-scm
  ];
  # its Requires-Dist for Python 3.14: colorama only on Windows
  dependencies = [
    pkgs.python-iniconfig
    pkgs.python-packaging
    pkgs.python-pluggy
    pkgs.python-pygments
  ]
  ++ lib.on (platform.os == "windows") [ pkgs.python-colorama ];
}
