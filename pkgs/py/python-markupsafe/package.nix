# setuptools finds no C compiler for the speedups module on Windows (its msvc compiler class looks
# for Visual Studio), and markupsafe then installs without it: the pure-Python implementation
{ package, buildPkgs }:
package {
  name = "python-markupsafe";
  uses = [ "python" ];
  python.module = "markupsafe";
  buildDependencies = [ buildPkgs.python-setuptools ];
}
