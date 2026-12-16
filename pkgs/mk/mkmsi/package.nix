# mkmsi: Windows Installer packages from directory trees, with the msi.dll and cabinet.dll every
# Windows has, instead of WiX (.NET) or msitools (glib, libgsf, gcab). For nix-installer
{ package }:
package {
  name = "mkmsi";
  version = "1";
  source = ./src;
  platforms.os = [ "windows" ];
  phases = [
    {
      name = "build";
      run = ''
        mkdir $"($c.out)/bin"
        (x cc -O2 -municode -o $"($c.out)/bin/mkmsi.exe" $"($c.src)/mkmsi.c"
          -lmsi -lcabinet -lbcrypt)
      '';
    }
  ];
  # needs arguments, and prints no version
  tests.version = false;
}
