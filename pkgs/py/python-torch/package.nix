# PyTorch as upstream builds it for Windows x64 with CUDA: the binary wheel from
# download.pytorch.org, not built here. The CUDA libraries it uses (cudart, cuBLAS, cuDNN, cuFFT,
# cuSPARSE, cuSOLVER, NVRTC and the like) come inside it, in torch/lib: those are NVIDIA's,
# proprietary, so the package is unfree and stays out of the public cache. What CUDA needs
# besides is the NVIDIA driver (nvidia-driver), installed on the machine.
{
  package,
  pkgs,
  fetch,
  sources,
}:
let
  wheel = sources.fetch "x86_64-windows";
in
package {
  name = "python-torch";
  platforms.os = [ "windows" ];
  platforms.cpu = [ "x86_64" ];
  platforms.abi = [ "msvc" ];
  uses = [ "python" ];
  python.backend = "wheel";
  python.module = "torch";
  # upstream's DLLs and extension modules as they are: no DWARF to split off
  debug = false;
  # installer reads the version, +cu130 included, and the tags from the wheel's file name: the
  # one in the url, which the download keeps
  source = fetch.file {
    name = "python-torch-${sources.version}-source";
    file = wheel;
    as = builtins.substring 33 (-1) (baseNameOf wheel);
  };
  # the wheel's Requires-Dist
  dependencies = [
    pkgs.python-filelock
    pkgs.python-typing-extensions
    pkgs.python-setuptools
    pkgs.python-sympy
    pkgs.python-networkx
    pkgs.python-jinja2
    pkgs.python-fsspec
  ];
}
