# GYP, the meta-build system NSS (and Node.js) generate their ninja builds with: the module
# (`gyp.script_main` is the program), and on Unix bin/gyp
{
  package,
  buildPkgs,
}:
package {
  name = "python-gyp-next";
  uses = [ "python" ];
  patches = [ ./lazy-ctypes.patch ];
  python.module = "gyp";
  buildDependencies = [ buildPkgs.python-setuptools ];
}
