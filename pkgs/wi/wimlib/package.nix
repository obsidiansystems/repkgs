{ package, ... }:
package {
  name = "wimlib";
  uses = [ "autotools" ];
  autotools.outOfTree = false; # the tests source tests/test_utils.sh from the build dir
  autotools.flags = [
    "--without-fuse" # mounting WIMs
    "--without-ntfs-3g" # applying to NTFS volumes directly
  ];
  tests.version = "wimlib-imagex --version";
}
