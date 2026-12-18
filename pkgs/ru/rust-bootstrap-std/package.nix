# upstream's std for the target, beside rust-bootstrap's host one when formatelf cross-builds
# (builder/systems/cargo.nu overlays <toolchain>-std). Shares rust-bootstrap's sources.toml.
# msvc: none of upstream's tarballs is pinned for it, so std is built from source
# (rust-bootstrap-sysroot), under this name, which cargo.nu looks up
{
  variant,
  pkgs,
  platform,
}:
if platform.libc == "msvc" then
  variant pkgs.rust-bootstrap-sysroot {
    edit = spec: spec // { name = "rust-bootstrap-std"; };
  }
else
  variant pkgs.rust-bootstrap {
    edit = spec: {
      inherit (spec) name prebuilt;
      source = "rust-std-${platform.cpu}";
      phases = [
        {
          name = "install";
          run = ''
            x sh install.sh $"--prefix=($c.out)" --disable-ldconfig
            rm -rf ...(glob $"($c.out)/lib/rustlib/{install.log,uninstall.sh,components,rust-installer-version,manifest-*}")
          '';
        }
      ];
      exports = false;
    };
  }
