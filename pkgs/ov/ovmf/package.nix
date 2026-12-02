# UEFI firmware for x86_64 VMs: Debian's build of EDK2's OVMF, until EDK2 is built here. For
# WFVM, whose Windows VMs boot it with secure boot. FV/ as nixpkgs' OVMF.fd has it: the combined
# OVMF.fd, and the 4M code and vars images, secure boot ones included (OVMF_VARS_4M.ms.fd has
# Microsoft's keys enrolled, which Windows wants). Not Debian's qemu firmware descriptors, which
# name /usr/share/OVMF
{ package, ... }:
package {
  name = "ovmf";
  prebuilt = true;
  phases = [
    {
      name = "install";
      run = ''
        mkdir $"($c.out)/FV"
        for f in (glob $"($c.src)/share/OVMF/*.fd") { cp $f $"($c.out)/FV/" }
        cp $"($c.src)/share/ovmf/OVMF.fd" $"($c.out)/FV/OVMF.fd"
      '';
    }
  ];
  tests.version = false; # firmware images, nothing to run
}
