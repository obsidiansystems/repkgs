{
  package,
  buildPkgs,
  platform,
  on,
}:
package {
  name = "expat";
  patches = [
    ./run-busybox-w32.patch
  ]
  # the tests' run.sh with sh: a Windows build machine has no bash
  ++ on (platform.os == "windows" && !platform.cross) [ ./run-sh.patch ];
  uses = [ "cmake" ];
  cmake.tool = buildPkgs.cmake-bootstrap; # cmake links this
  cmake.defs = {
    EXPAT_BUILD_DOCS = false;
    EXPAT_BUILD_EXAMPLES = false;
  };
}
