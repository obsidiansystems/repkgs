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
  # xlwingslib, that Rust extension, only backs the "calamine" engine (reading files without Excel), which
  # xlwings goes without when the module is missing. It imports bcryptprimitives.dll, a system DLL
  # with no import library in the SDK, which builder/pe.nu therefore does not count as the OS's.
  phases.after."python.install" = [
    {
      name = "no-xlwingslib";
      run = ''
        rm ...(files $"($c.out)/lib/python3*/site-packages/xlwings/xlwingslib.*.pyd")
      '';
    }
  ];
  # the wheel's Requires-Dist on Windows
  dependencies = [ pkgs.python-pywin32 ];
}
