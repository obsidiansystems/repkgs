{ package, buildPkgs }:
package {
  name = "python-networkx";
  uses = [ "python" ];
  python.module = "networkx";
  buildDependencies = [ buildPkgs.python-setuptools ];
}
