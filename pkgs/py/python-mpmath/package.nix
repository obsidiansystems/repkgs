{ package, buildPkgs }:
package {
  name = "python-mpmath";
  uses = [ "python" ];
  python.module = "mpmath";
  buildDependencies = [
    buildPkgs.python-setuptools
    buildPkgs.python-setuptools-scm
  ];
}
