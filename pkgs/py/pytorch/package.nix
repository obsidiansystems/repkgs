# bin/python: our cpython with PyTorch (python-torch) and NumPy importable, for Windows x64 with
# CUDA. Unfree through python-torch's CUDA libraries.
{ pkgs }:
pkgs.cpython.withPackages {
  name = "pytorch";
  packages = [
    pkgs.python-torch
    pkgs.python-numpy
  ];
  platforms.os = [ "windows" ];
  platforms.cpu = [ "x86_64" ];
  platforms.abi = [ "msvc" ];
}
