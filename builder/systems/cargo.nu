use ../core.nu *
use ../sys-libs.nu

# cargo build/test/install, offline against a vendored registry snapshot. rustc goes through jig's cache.
export const OPTIONS = {
  features: {default: [], doc: "--features"}
  noDefaultFeatures: {default: false, doc: "--no-default-features"}
  flags: {default: [], doc: "extra arguments for cargo build and cargo test"}
  skipTests: {default: [], doc: "cargo test --skip filters (substring of the test path)"}
  cratePatches: {default: {}, doc: "crate name -> patches applied to its vendored copy (-p1 inside the crate)"}
  git: {default: {}, doc: "repository URL (as Cargo.toml spells it) -> its tree, for crates the lock pins by commit (with `fetch.cargoVendor { git }`)"}
  dyndrv: {default: false, doc: "build through cargo-dyndrv: a derivation per crate compile (nix/package.nix `units`)"}
  units: {default: [], doc: "with `dyndrv`: the cargo targets whose outputs the package takes (default: its `bin`, else its name); a cdylib by its library name"}
  targetStd: {default: true, doc: "when cross, build against <tool>-std, the target's standard library (false: the package builds it, rust-bootstrap-sysroot)"}
}

# features and `cargo.flags`, for build and test alike
def args [o: record<features: list<string>, noDefaultFeatures: bool, flags: list<string>>]: nothing -> list<string> {
  [
    (if $o.noDefaultFeatures { "--no-default-features" })
    (if ($o.features | is-not-empty) { $"--features=($o.features | str join ',')" })
  ] | compact | append $o.flags
}

# CARGO_HOME + config.toml (vendored registry, offline, linker=cc), path remaps
export def --env setup []: nothing -> nothing {
  let o = (options cargo)
  let vendor = (if ($o.cratePatches | is-empty) { $o.deps } else { patched-vendor $o.deps $o.cratePatches })
  sys-libs check (project-dir cargo) (ctx).spec.sys
  configure $vendor $"((ctx).build)/cargo-home" --git $o.git --no-target-std=(not $o.targetStd)
}

# Also used for a cargo run inside another build system (pyapp's Rust sdists). `vendor` is null
# when the source vendors its own crates, `home` becomes CARGO_HOME
# `git`: repository URL -> tree, whose crates replace the lock's git ones ([patch.<url>])
export def --env configure [vendor: any, home: string, --git: record = {}, --no-target-std]: nothing -> nothing {
  let c = (ctx)
  load-env {CARGO_HOME: $home, CARGO_TARGET_DIR: $"($c.build)/target", RUSTC: (tool rustc)}
  mkdir $env.CARGO_HOME
  let host = (^rustc -vV | lines | parse "host: {t}" | get t.0)
  let target = $c.platform.rustTriple
  $env.CARGO_BUILD_TARGET = $target
  # -sys crates: link our libraries (builder/sys-libs.nu). pkg-config, their usual probe,
  # refuses to answer under --target without ALLOW_CROSS
  let sys = (sys-libs env-for cargo $c.deps)
  load-env ({PKG_CONFIG_ALLOW_CROSS: "1"} | merge $sys)
  if ($sys | is-not-empty) { note sys-libs ($sys | columns | str join " ") }
  # bindgen asks a clang executable for its include dirs: ours, not a bare one found on PATH
  $env.CLANG_PATH = (which cc | get 0.path)
  # cross: the toolchain carries std for the build machine only, the target's is <toolchain>-std
  # (cargo.tools), its sysroot for the target's units (cargo gives build scripts and proc macros,
  # built for the build machine, none of the target's rustflags). A store path, which the
  # per-crate derivations of `cargo.dyndrv` can read
  let sysroot = (if $c.platform.cross and not $no_target_std {
    [$"--sysroot=(tool-root $"((exports-of (tool rustc | path dirname -n 2)).name)-std")"]
  } else { [] })
  # rustflags in config (RUSTFLAGS from the environment would replace them): panic strings embed
  # source paths, map build tree, cargo home, vendor dir and `git` trees away. Frame pointers like the C side
  # `deps` null: the source vendors (or has no) dependencies. An empty FROM would match every path
  let remap = ({"/src": $c.src, "/cargo": $env.CARGO_HOME, "/vendor": $vendor} | items {|to, from| if $from != null { $"--remap-path-prefix=($from)=($to)" } } | compact) ++ ($git | values | enumerate | each { $"--remap-path-prefix=($in.item)=/git/($in.index)" })
  # msvc: rustc links with link.exe's flags, so lld-link, which finds the CRT and SDK libraries
  # of our sysroot as cc's config tells clang (-Xmicrosoft-*-root)
  let msvc = (if $c.platform.libc == "msvc" {
    let s = $c.platform.sysroot
    let sdk = (ls $"($s)/sdk/Lib" | get name | first)
    let arch = (if $c.platform.cpu == "x86_64" { "x64" } else { "arm64" })
    [$"-Clinker=(tool lld-link)"] ++ ([$"($s)/crt/lib/($arch)" $"($sdk)/ucrt/($arch)" $"($sdk)/um/($arch)"] | each { $"-Clink-arg=/LIBPATH:($in)" })
  } else { [] })
  let rustflags = ($remap ++ ["-Cforce-frame-pointers=yes"] ++ $sysroot)
  let target_flags = ($rustflags ++ $msvc)
  let source = (if $vendor == null { {} } else { {source: {crates-io: {replace-with: vendored}, vendored: {directory: $vendor}}} })
  let patch = (if ($git | is-empty) { {} } else { {patch: ($git | items {|url, tree| {$url: (git-crates $tree)} } | into record)} })
  $source | merge $patch | merge {
    net: {offline: true}
    build: {jobs: $c.njobs}
    # host first: natively it is the target and cc wins
    target: ({} | upsert $host {linker: $env.CC_FOR_BUILD, rustflags: $rustflags} | upsert $target {linker: cc, rustflags: $target_flags})
  } | to toml | save -f $"($env.CARGO_HOME)/config.toml"
  hide-env -i RUSTFLAGS
}

# the vendor dir with the named crates copied out and patched, the rest symlinked
def patched-vendor [deps: string, patches: record]: nothing -> string {
  let dir = $"((ctx).build)/vendor"
  mkdir $dir
  let names = (ls -s $deps | get name)
  for n in $names { ^ln -s $"($deps)/($n)" $"($dir)/($n)" }
  for p in ($patches | transpose crate files) {
    let hits = ($names | where { ($in | parse -r '^(?<n>.+)-\d[^-]*$' | get -o n.0) == $p.crate })
    if ($hits | is-empty) { error make {msg: $"cargo.cratePatches: no vendored crate ($p.crate)"} }
    for n in $hits {
      rm $"($dir)/($n)"
      ^cp -r $"($deps)/($n)" $"($dir)/($n)"
      ^chmod -R u+w $"($dir)/($n)"
      for f in $p.files { note patch $"($n): ($f)"; ^patch -d $"($dir)/($n)" -p1 -F0 -i $f }
    }
  }
  $dir
}

export def workdir []: nothing -> string { project-dir cargo }

# cargo build --release, or with `cargo.dyndrv` the binaries the per-crate derivations built
export def build []: nothing -> nothing {
  let units = ((attrs).cargoUnits? | default null)
  if $units != null { collect-units $units; return }
  x cargo build --release --offline ...(args (options cargo))
}
# cargo test --release, tests.parallel as --test-threads, cargo.skipTests as --skip filters
export def test []: nothing -> nothing {
  let o = (options cargo)
  # Windows finds a program's DLLs on PATH: the test binaries need the dependencies' (pcre2's)
  let c = (ctx)
  let dlls = (if $c.platform.os == "windows" { $c.deps | each {|d| [$"($d.root)/bin"] ++ (exports-of $d.root).dllDirs } | flatten | where { path exists } } else { [] })
  let path = ($env | columns | where { ($in | str lowercase) == path } | get -o 0 | default PATH)
  load-env {$path: ($dlls ++ ($env | get $path | if ($in | describe) =~ "^list" { $in } else { $in | split row (char esep) }))}
  x cargo test --release --offline ...(args $o) -- --test-threads (test-jobs) ...($o.skipTests | each { [--skip $in] } | flatten)
}
# the executables cargo built -> $out/bin (those in `bin` when the spec names some), as go does
export def install []: nothing -> nothing {
  let c = (ctx)
  # with CARGO_BUILD_TARGET set cargo always builds into target/<triple>/
  let release = $"($env.CARGO_TARGET_DIR)/($env.CARGO_BUILD_TARGET)/release"
  # cargo's own files there: lib*.rlib/.so/.d and .cargo-lock; the rest are the [[bin]] targets
  let built = (ls -s $release | where type == file and name !~ '^lib|\.(d|rlib|pdb)$|^\.' | get name)
  let exe = $c.platform.ext.exe
  install-bins $release ($built | where { $c.spec.bin? == null or ($in | str replace -r $'\($exe)$' "") in $c.spec.bin })
}

# the packages of a git checkout (any Cargo.toml with a [package] below `tree`) as [patch] entries
# name -> {path}. Path dependencies inside it resolve there, workspace inheritance included
def git-crates [tree: string]: nothing -> record {
  files $"($tree)/**/Cargo.toml" | each {|m| {m: $m, t: (open $m)} } | where { $in.t.package?.name? != null } | each {|e| {($e.t.package.name): {path: ($e.m | path dirname)}} } | into record
}

# `cargo.dyndrv`, in nix/package.nix's `units` producer (builder-rpc-v0): cargo-dyndrv reads
# cargo's unit graph, writes a derivation per crate compile and submits each binary's as output
# `<bin>.drv`. Its tools must be store paths: the derivations it writes run them
export def units []: nothing -> nothing {
  let a = (attrs)
  let c = (ctx)
  let o = (options cargo)
  let helpers = (tool cargo-dyndrv | path dirname)
  # `--unit-graph` and `config get` are unstable
  $env.__CARGO_TEST_CHANNEL_OVERRIDE_DO_NOT_USE_THIS = "nightly"
  # the target's rustflags as cargo merges them: configure's (frame pointers, --sysroot when
  # cross) and the project's own .cargo/config.toml. Not the remaps, which name this build's
  # directories: what cargo-dyndrv compiles is in the store, and it remaps that itself
  let rustflags = (try { ^cargo -Zunstable-options config get --format json-value $"target.($env.CARGO_BUILD_TARGET).rustflags" | from json } catch { [] })
  load-env {
    # cargo-dyndrv names the derivations it submits after `name` and submits only `outputs`
    CARGO_DYNDRV_IN_DRV: "", name: $a.name, outputs: ($a.outputs | columns | str join " ")
    CARGO: (tool cargo), RUSTDOC: (tool rustdoc)
    CC: (tool cc), CXX: (tool c++), HOST_CC: (tool $env.CC_FOR_BUILD), HOST_CXX: (tool $env.CXX_FOR_BUILD)
    ENV_WRAP: $"($helpers)/env-wrap", BUILD_WRAP: $"($helpers)/build-wrap", TARGET_ENV: $"($helpers)/target-env"
    LN: (tool ln)
    CARGO_ENCODED_RUSTFLAGS: ($rustflags | where { not ($in | str starts-with "--remap-path-prefix") } | str join (char -u "1f"))
    # what jig's cc adds to target command lines (env.nu package-cc), and the archiver the cc
    # crate runs (it looks for `ar` on PATH otherwise), in every derivation
    AR: (tool $env.AR), RANLIB: (tool $env.RANLIB)
    # and offline for build scripts that run cargo themselves (shadow-rs runs `cargo tree`, which
    # otherwise waits on the network the sandbox lacks)
    CARGO_NET_OFFLINE: "true"
    CARGO_DYNDRV_PASS_ENV: "PKGS_CC AR RANLIB CARGO_NET_OFFLINE"
    EXTERN_PATH: (extern-file $c)
  }
  # binaries only, unless `cargo.units` names the targets: a library of the same name as a
  # binary would be a second root called the same
  let only = (if ($o.units | is-empty) { [--bins] } else { [] })
  x cargo-dyndrv build --release --offline ...$only ...(args $o)
}

# cargo-dyndrv's `extern` (what a build script needs from outside cargo, per package id) for the
# -sys crates whose library is a dependency (builder/sys-libs.nu): their variables, pkg-config
# over the dependencies' .pc files, and every store path in those as inputs. Written as a file
def extern-file [c: record]: nothing -> string {
  let lock = (open --raw $"(project-dir cargo)/Cargo.lock" | from toml | get package | where { $in.source? != null })
  let pkg_config = (which pkg-config | get -o 0.path)
  let common = ({PKG_CONFIG_PATH: ($env.PKG_CONFIG_PATH? | default "")} | merge (if $pkg_config != null { {PKG_CONFIG: $pkg_config} } else { {} }))
  # store paths found in the values, `/` for `\` (Windows), as Nix spells them: `<store>/<name>`
  let store = ($env.NIX_STORE | str replace -a '\' '/' | str replace -ra '([.+*?()\[\]{}|^$])' '\$1')
  let entries = (sys-libs entries-for cargo $c.deps | each {|e|
    let vars = ($common | merge $e.env)
    let path = (if $pkg_config != null { [($pkg_config | path dirname)] } else { [] })
    let refs = ($vars | values | append $path | each { str replace -a '\' '/' | parse -r $"($store)/\([a-z0-9]{32}-[^/:;\\s\"]+\)" | get capture0 } | flatten | uniq | each { $"($env.NIX_STORE)/($in)" })
    $lock | where name == $e.locked | each {|p| {($"(($p.source | split row '#').0)#($p.name)@($p.version)"): {inputs: $refs, env: $vars, path: $path}} }
  } | flatten)
  let file = $"((ctx).build)/extern.json"
  $entries | reduce -f {} {|it, acc| $acc | merge $it } | to json | save -f $file
  if ($entries | is-not-empty) { note extern ($entries | each { columns } | flatten | str join " ") }
  $file
}

# the binaries of `cargoUnits` (name -> rustc's output directory for it) where `install` looks
def collect-units [units: record]: nothing -> nothing {
  let release = $"($env.CARGO_TARGET_DIR)/($env.CARGO_BUILD_TARGET)/release"
  mkdir $release
  let exe = (ctx).platform.ext.exe
  for u in ($units | transpose name dir) {
    # what rustc left besides metadata: the executable, shared or static library (an rlib when
    # `cargo.units` names a library), an import library, a .pdb. rustc names an executable after
    # --crate-name, which has `_` for `-`
    for f in (ls -s $u.dir | where type == file and name !~ '\.(d|rmeta)$' | get name) {
      let to = (if $f == $"($u.name | str replace -a '-' '_')($exe)" { $"($u.name)($exe)" } else { $f })
      note unit $"($u.name): ($f) -> ($to)"
      ^cp $"($u.dir)/($f)" $"($release)/($to)"
    }
  }
}
