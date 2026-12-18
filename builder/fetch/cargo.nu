#!/usr/bin/env nu
# Producer for fetch.cargoVendor { source }: reads Cargo.lock from the source and emits one
# builtin:fetchurl per registry crate (hash = the lock's checksum, so no hash of ours) plus a
# cargo-vendor derivation unpacking them into the layout [source.vendored] wants. Crates of the
# `git` repositories (a JSON list of URLs) are left out: the package patches them in from trees
# of its own.
use dyn-drv.nu

const CRATES_IO = "registry+https://github.com/rust-lang/crates.io-index"

def main []: nothing -> nothing {
  let git = ($env.git? | default "[]" | from json)
  let v = (vendor-layout (open --raw $"($env.source)/Cargo.lock") "" --git $git)
  dyn-drv collect cargo-vendor $v.layout $v.drvs
}

# fetchurl derivations plus collect layout for one Cargo.lock, under `prefix`/ (fetch/pypi-vendor.nu
# puts several side by side). Workspace members have no `source`, everything else must be crates.io
# or from one of the `git` repositories
export def vendor-layout [lock: string, prefix: string, --git: list<string> = []]: nothing -> record<layout: list<any>, drvs: list<string>> {
  let packages = ($lock | from toml | get package | where {|p| not (from-git $p.source? $git) })
  let foreign = ($packages | where {|p| $p.source? != null and $p.source? != $CRATES_IO })
  if ($foreign | is-not-empty) {
    error make {msg: $"cargoVendor: unsupported sources: ($foreign | select name source | to nuon)"}
  }
  let crates = ($packages | where {|p| $p.source? == $CRATES_IO } | each {|c|
    {dir: $"($prefix)($c.name)-($c.version)", checksum: $c.checksum, file: $"($c.name)-($c.version).tar.gz"
      url: $"https://static.crates.io/crates/($c.name)/($c.name)-($c.version).crate", sha256: $c.checksum}
  } | dyn-drv fetchurls)
  let layout = ($crates | each {|c| [{unpack: $c.out, to: $c.dir} (dyn-drv json-file $"($c.dir)/.cargo-checksum.json" {files: {}, package: $c.checksum})] } | flatten)
  {layout: $layout, drvs: ($crates | get -o drv | default [])}
}

# whether a lock `source` (git+<url>?branch=…#<commit>) is a crate of one of the `git` repositories
def from-git [source: any, git: list<string>]: nothing -> bool {
  $source != null and ($git | any {|u| $source | str starts-with $"git+($u)" })
}
