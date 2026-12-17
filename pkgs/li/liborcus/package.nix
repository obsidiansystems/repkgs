# import filters for spreadsheet documents, without its own spreadsheet model
{ package, pkgs }:
package {
  name = "liborcus";
  uses = [ "autotools" ];
  autotools.flags = [
    "--disable-spreadsheet-model"
    "--disable-python"
    "--disable-werror"
  ];
  # its boost.m4 tries the compiler's default path only after `cd ""` fails under sh, so it never
  # finds the headers unless told where boost is
  phases.replace."autotools.configure" = {
    name = "configure";
    run = ''
      $env.BOOST_ROOT = ($c.deps | where name == boost | get 0.root)
      autotools configure
    '';
  };
  dependencies = [
    pkgs.boost
    pkgs.zlib
    pkgs.mdds
  ];
}
