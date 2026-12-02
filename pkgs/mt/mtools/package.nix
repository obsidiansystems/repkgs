{ package, ... }:
package {
  name = "mtools";
  uses = [ "autotools" ];
  autotools.flags = [
    "--sysconfdir=/etc" # the machine's mtools.conf
    "--disable-floppyd" # an X11 floppy server
  ];
}
