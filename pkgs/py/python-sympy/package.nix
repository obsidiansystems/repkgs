{
  package,
  pkgs,
  buildPkgs,
}:
package {
  name = "python-sympy";
  uses = [ "python" ];
  python.module = "sympy";
  buildDependencies = [ buildPkgs.python-setuptools ];
  dependencies = [ pkgs.python-mpmath ];
}
