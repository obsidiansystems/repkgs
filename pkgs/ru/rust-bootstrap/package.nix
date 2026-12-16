# Upstream's rustc + cargo + rust-std binaries under an ld.so launcher: the stage0 that builds
# `rust`, nothing else depends on it. `prebuilt = "ldso"` rather than the implant because
# formatelf, which does the implanting, needs cargo to exist first.
#
# On Windows it is the toolchain cargo builds use (no `rust` from source there yet):
# upstream's `x86_64-pc-windows-gnullvm` (mingw-w64 with clang, lld and libunwind, as our `cc`).
# Its PEs import only system DLLs and those shipped beside them (libunwind.dll, std, the driver).
{
  package,
  pkgs,
  platform,
  sources,
}:
let
  windows = platform.os == "windows";
  # the windows sources are keyed by cpu and os, the linux ones by cpu alone
  key = name: "${name}-${platform.cpu}" + (if windows then "-windows" else "");
in
package {
  name = "rust-bootstrap";
  source = key "rustc";
  env.components = toString [
    (sources.fetch (key "cargo"))
    (sources.fetch (key "rust-std"))
  ];
  prebuilt = "ldso";
  dependencies =
    if windows then
      [ ]
    else
      [
        pkgs.zlib
        pkgs.libgcc-shim
      ];
  phases = [
    {
      name = "install";
      run =
        if windows then
          # no sh for install.sh: each tarball's `components` names directories laid out as the
          # prefix, copied over $out together. rustc links through `cc` (cargo.nu), so the
          # self-contained linkers under rustlib/<triple>/bin go, as on linux. So do the second
          # copy of std's DLL in rustlib/<triple>/lib (for `-C prefer-dynamic` programs) and
          # libexec's rust-analyzer server: with every DLL rustc, cargo and rustdoc import beside
          # them in bin/, they need no PE launcher (builder/pe.nu), which would move them out of
          # bin/ and away from those DLLs
          ''
            mkdir $c.out
            for d in (["."] ++ ($env.components | split row " ")) {
              for comp in (open --raw $"($d)/components" | lines | where { $in != "" }) {
                for e in (ls -a $"($d)/($comp)" | get name | where { ($in | path basename) != "manifest.in" }) {
                  ^cp -r $e $c.out
                }
              }
            }
            rm -rf $"($c.out)/lib/rustlib/($c.platform.rustTriple)/bin" $"($c.out)/etc" $"($c.out)/libexec"
            rm -f ...(files $"($c.out)/lib/rustlib/($c.platform.rustTriple)/lib/*.dll")
          ''
        else
          ''
            for d in (["."] ++ ($env.components | split row " ")) {
              x sh $"($d)/install.sh" $"--prefix=($c.out)" --disable-ldconfig
            }
            rm -rf $"($c.out)/lib/rustlib/($c.platform.rustTriple)/bin" $"($c.out)/etc"
            # install.sh's bookkeeping names the prefix
            rm -f $"($c.out)/lib/rustlib/install.log" ...(files $"($c.out)/lib/rustlib/manifest-*")
            # rustc >= 1.90 links x86_64-linux-gnu through its "self-contained" gcc-ld/ld.lld, build
            # scripts included: make that cc's lld
            let gcc_ld = $"($c.out)/lib/rustlib/($c.platform.rustTriple)/bin/gcc-ld"
            mkdir $gcc_ld
            ^ln -s (tool ld | path expand) $"($gcc_ld)/ld.lld"
          '';
    }
  ];
  bin = [
    "rustc"
    "cargo"
  ];
  tests.version = "-V";
  exports = false;
}
