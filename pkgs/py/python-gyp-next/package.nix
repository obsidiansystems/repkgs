# GYP, the meta-build system NSS (and Node.js) generate their ninja builds with
{
  package,
  buildPkgs,
}:
package {
  name = "python-gyp-next";
  uses = [ "python" ];
  python.module = "gyp";
  buildDependencies = [ buildPkgs.python-setuptools ];
  bin = [ "gyp" ];
  tests.version = false; # gyp --version prints the package's own idea of it
}
