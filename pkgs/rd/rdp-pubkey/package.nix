# SSH keys for RDP logons. On Windows the server side: the security package LSASS loads
# (rdppk-ap.dll), the credential provider LogonUI loads (rdppk-cp.dll) and a test program. On
# Linux the client: librdppk_sspi.so, the SSPI module FreeRDP loads for NLA, with
# rdp-pubkey-token and rdp-pubkey-connect. (The repo's nix/package.nix and nix/client/package.nix,
# in-tree; keep those in sync with this.)
{
  package,
  platform,
  on,
}:
let
  windows = platform.os == "windows";
in
package {
  name = "rdp-pubkey";
  platforms.os = [
    "windows"
    "linux"
  ];
  uses = [ "cargo" ];
  # Linux: the client module alone; the workspace's other members are Windows' (they build to
  # nothing there)
  cargo.flags = on (!windows) [
    "-p"
    "rdppk-sspi"
  ];
  # the targets taken from cargo-dyndrv's per-crate derivations (`cargo.dyndrv`): the cdylibs by
  # their library names, and the programs
  cargo.units =
    if windows then
      [
        "rdppk_ap"
        "rdppk_cp"
        "rdppk_sspi"
        "rdppk-lsatest"
        "rdppk-verify"
        "rdp-pubkey-token"
      ]
    else
      [
        "rdppk_sspi"
        "rdp-pubkey-token"
      ];
  phases.after."cargo.install" = [
    (
      if windows then
        # LSASS and LogonUI load the DLLs by these names; cargo names a cdylib after its crate
        {
          name = "dll-names";
          run = ''
            for n in [ap cp] {
              mv $"($c.out)/bin/rdppk_($n).dll" $"($c.out)/bin/rdppk-($n).dll"
            }
          '';
        }
      else
        # cargo's install takes executables only (rdp-pubkey-token): the module is a cdylib
        {
          name = "module-and-script";
          run = ''
            mkdir $"($c.out)/lib"
            cp $"($env.CARGO_TARGET_DIR)/($env.CARGO_BUILD_TARGET)/release/librdppk_sspi.so" $"($c.out)/lib/"
            cp $"($c.src)/client/rdp-pubkey-connect" $"($c.out)/bin/"
          '';
        }
    )
  ];
  tests.version = false;
}
