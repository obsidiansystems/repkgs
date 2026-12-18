# The standard library (core, alloc, std, proc_macro, test and what they use) for
# rust-bootstrap's rustc, built from the rust-src of the same version through cargo-dyndrv, one
# derivation per crate, and laid out as a sysroot: `rustc --sysroot <this>`. As `-Zbuild-std`
# does it: `library/` is a cargo workspace, RUSTC_BOOTSTRAP lets a stable rustc build it. A first
# step towards building rust itself that way (PLAN.md)
{
  package,
  buildPkgs,
  platform,
  on,
}:
let
  # every library of std's closure, each a root so cargo-dyndrv submits it: `units`
  # names them as rustc does (`_` for `-`), `-p` as cargo does
  crates = [
    "sysroot"
    "std"
    "core"
    "alloc"
    "compiler_builtins"
    "panic_abort"
    "panic_unwind"
    "proc_macro"
    "test"
    "unwind"
    "std_detect"
    "cfg-if"
    "hashbrown"
    "rustc-demangle"
    "rustc-literal-escaper"
    "getopts"
    "rustc-std-workspace-core"
    "rustc-std-workspace-alloc"
    "rustc-std-workspace-std"
  ]
  # what std talks to the OS through
  ++ (if platform.os == "windows" then [ "windows-link" ] else [ "libc" ]);
  triple = platform.rustTriple;
  # as cargo spells it in variable names
  envTriple = builtins.replaceStrings ([ "-" ] ++ lower) ([ "_" ] ++ upper) triple;
  lower = chars "abcdefghijklmnopqrstuvwxyz";
  upper = chars "ABCDEFGHIJKLMNOPQRSTUVWXYZ";
  chars = s: builtins.genList (i: builtins.substring i 1 s) (builtins.stringLength s);
in
package {
  name = "rust-bootstrap-sysroot";
  platforms.os = [
    "linux"
    "windows"
  ];
  uses = [ "cargo" ];
  cargo = {
    tool = buildPkgs.rust-bootstrap;
    # it is the target's std: where none is given (msvc), rust-bootstrap-std is this
    targetStd = false;
    dyndrv = true;
    root = "rust-src/lib/rustlib/src/rust/library";
    # library/ vendors its crates itself (.cargo/config.toml)
    deps = null;
    flags = builtins.concatMap (c: [
      "-p"
      c
    ]) crates;
    units = map (builtins.replaceStrings [ "-" ] [ "_" ]) crates;
  };
  env = {
    RUSTC_BOOTSTRAP = "1";
    # as cargo gives the standard library's crates under -Zbuild-std: what they do not mark
    # stable is unstable, so std may use hashbrown's functions in its const ones
    "CARGO_TARGET_${envTriple}_RUSTFLAGS" = "-Zforce-unstable-if-unmarked";
  };
  phases = {
    remove = [ "cargo.test" ];
    # the libraries where rustc looks under --sysroot
    replace."cargo.install" = [
      {
        name = "sysroot";
        run = ''
          let lib = $"($c.out)/lib/rustlib/${triple}/lib"
          mkdir $lib
          let release = $"($env.CARGO_TARGET_DIR)/($env.CARGO_BUILD_TARGET)/release"
          for f in (ls -s $release | where name =~ '\.(rlib|so|dll|lib)$' | get name) { cp $"($release)/($f)" $lib }
        '';
      }
    ]
    # a program built against it, where one runs here
    ++ on (!platform.cross) [
      {
        name = "hello";
        run = ''
          "fn main() { println!(\"hello from our std\"); }" | save -f hello.rs
          let exe = $"hello($c.platform.ext.exe)"
          x rustc --sysroot $c.out -O hello.rs -o $exe
          let said = (^$"./($exe)" | str trim)
          if $said != "hello from our std" { error make {msg: $"hello printed ($said)"} }
        '';
      }
    ];
  };
  tests.version = false;
}
