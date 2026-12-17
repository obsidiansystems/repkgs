# NumPy as upstream builds it for Windows x64: the binary wheel from PyPI (OpenBLAS and the MSVC
# C++ runtime it needs inside, under numpy.libs), not built here yet
{
  package,
  fetch,
  sources,
}:
package {
  name = "python-numpy";
  platforms.os = [ "windows" ];
  platforms.cpu = [ "x86_64" ];
  platforms.abi = [ "msvc" ];
  uses = [ "python" ];
  python.backend = "wheel";
  python.module = "numpy";
  # upstream's DLLs and extension modules as they are: no DWARF to split off
  debug = false;
  source = fetch.file {
    name = "python-numpy-${sources.version}-source";
    file = sources.fetch "x86_64-windows";
    as = "numpy-${sources.version}-cp314-cp314-win_amd64.whl";
  };
}
