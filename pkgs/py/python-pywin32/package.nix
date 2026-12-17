# pywin32 as upstream builds it for Windows x64: the binary wheel from PyPI, not built here yet
{
  package,
  fetch,
  sources,
}:
package {
  name = "python-pywin32";
  platforms.os = [ "windows" ];
  platforms.cpu = [ "x86_64" ];
  platforms.abi = [ "msvc" ];
  uses = [ "python" ];
  python.backend = "wheel";
  python.module = "win32api";
  # upstream's DLLs and extension modules as they are: no DWARF to split off
  debug = false;
  source = fetch.file {
    name = "python-pywin32-${sources.version}-source";
    file = sources.fetch "x86_64-windows";
    as = "pywin32-${sources.version}-cp314-cp314-win_amd64.whl";
  };
  # The wheel puts most modules (win32api, pywintypes, pythoncom, ...) in win32/ and win32/lib/,
  # which its pywin32.pth adds to sys.path. A .pth works only in a site directory, and
  # withPackages puts site-packages on PYTHONPATH, which is not one: so the modules move up into
  # site-packages itself. pywintypes and pythoncom find their DLLs in pywin32_system32/ there
  # by searching sys.path. Left out: Pythonwin, the MFC IDE (its modules import mfc140u.dll,
  # which nothing here provides), and win32comext.axdebug, ActiveX script debugging, which
  # imports axscript.pyd by name from another directory, and win32print, which imports
  # WINSPOOL.DRV, a system DLL that builder/pe.nu does not know by its .drv extension.
  phases.after."python.install" = [
    {
      name = "flatten";
      run = ''
        let sp = (files --dirs $"($c.out)/lib/python3*/site-packages" | first)
        for d in ["win32" "win32/lib"] {
          ls $"($sp)/($d)" | where type == file | each {|f| mv $f.name $sp } | ignore
        }
        rm -r $"($sp)/pythonwin" $"($sp)/win32comext/axdebug" $"($sp)/win32print.pyd"
      '';
    }
  ];
}
