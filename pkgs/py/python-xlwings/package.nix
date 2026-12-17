# xlwings as upstream builds it for Windows x64 and CPython 3.14: the binary wheel from PyPI,
# as its sdist needs maturin and Rust for the xlwingslib extension, not built for msvc here yet
{
  package,
  pkgs,
  fetch,
  sources,
}:
package {
  name = "python-xlwings";
  platforms.os = [ "windows" ];
  platforms.cpu = [ "x86_64" ];
  platforms.abi = [ "msvc" ];
  uses = [ "python" ];
  python.backend = "wheel";
  python.module = "xlwings";
  # upstream's extension module as it is: no DWARF to split off
  debug = false;
  source = fetch.file {
    name = "python-xlwings-${sources.version}-source";
    file = sources.fetch "x86_64-windows";
    as = "xlwings-${sources.version}-cp314-cp314-win_amd64.whl";
  };
  # the wheel's Requires-Dist on Windows
  dependencies = [ pkgs.python-pywin32 ];
}
