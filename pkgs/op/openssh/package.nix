{ package, pkgs, ... }:
package {
  name = "openssh";
  uses = [ "autotools" ];
  dependencies = [
    pkgs.openssl
    pkgs.zlib
  ];
  # ssh, scp, sshd and co. run their helpers (ssh-sk-helper, sshd-session, …) relative to
  # themselves rather than at a compiled-in prefix
  patches = [ ./relocatable.patch ];
  autotools.flags = [
    "--sysconfdir=/etc/ssh" # the machine's ssh_config, sshd_config and host keys
    "--with-privsep-path=/var/empty"
    "--with-pid-dir=/run"
    "--with-default-path=/usr/bin:/bin:/usr/sbin:/sbin" # not with $out/bin added
    "--disable-strip"
  ];
  # `install` also writes /etc/ssh and makes host keys, which are the machine's
  autotools.installTarget = [ "install-nosysconf" ];
  # `make tests` starts sshd and logs in as the build user
  tests.run = false;
  tests.version = "ssh -V"; # no --version
}
