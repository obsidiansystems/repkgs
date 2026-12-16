# exports.json: what a package offers dependents (include, lib, pkgconfig, aclocal dirs relative
# to its root, libs, env, propagate), read with defaults from the tree and written by finish.
# env.nu turns the closure of these into search paths

use glob.nu [files]
use names.nu [linkable-libs]

def existing [root: path, rels: list<string>]: nothing -> list<string> { $rels | where {|d| $"($root)/($d)" | path exists } }

# a package's exports with defaults filled in. Used for dependencies and for writing our own
export def exports-of [p: path]: nothing -> record<name: string, includeDirs: list<string>, libDirs: list<string>, libs: list<string>, pkgconfigDirs: list<string>, aclocalDirs: list<string>, env: record, propagate: list<string>, dllDirs: list<string>, out: string> {
  let f = $"($p)/exports.json"
  let e = if ($f | path exists) { open $f } else { {} }
  let expand = {|s| $s | str replace -a "{root}" $p | str replace -a "{store}" ($p | path dirname) }
  {
    # package name as build systems key on it (sys-libs.nu, dep-root); the store name is <hash>-<name>[-<platform>]
    name: ($e.name? | default { $p | path basename | str substring 33.. | str replace -r '-(x86_64|aarch64|riscv64|loongarch64|powerpc64le)-[\w-]+$' '' })
    includeDirs: ($e.includeDirs? | default { existing $p ["include"] })
    libDirs: ($e.libDirs? | default { existing $p ["lib"] })
    libs: ($e.libs? | default [])
    pkgconfigDirs: ($e.pkgconfigDirs? | default { existing $p ["lib/pkgconfig" "share/pkgconfig"] })
    aclocalDirs: ($e.aclocalDirs? | default { existing $p ["share/aclocal"] })
    # `{root}` in values: this package's own store path (kept relative in exports.json so the output stays relocatable)
    env: ($e.env? | default {} | items {|k, v| [$k (do $expand $v)] } | into record)
    propagate: ($e.propagate? | default [])
    # PE: what RUNPATH would record (builder/launchers.nu)
    dllDirs: ($e.dllDirs? | default [] | each { do $expand $in })
    # a `dev` output names its package's `out`, which holds what runs (DLLs) and the rest
    out: ($e.out? | default $p | do $expand $in)
  }
}

# dependencies plus everything they `propagate`, breadth first, each once. `roots` are what the
# build links against: a package's `dev` output where it has one (Windows), whose exports name
# its `out`. Each record's `root` is the `out` (what runs: DLLs, scripts, site-packages), `dev`
# the tree with headers, libraries, pkg-config and cmake files (the same path without a `dev`)
export def dep-closure [roots: list<string>]: nothing -> list<record> {
  mut done = []
  mut todo = $roots
  while ($todo | is-not-empty) {
    let p = ($todo | first)
    $todo = ($todo | skip 1)
    if $p in ($done | get dev) { continue }
    let e = (exports-of $p)
    let d = ($e | insert root $e.out | insert dev $p)
    $done ++= [$d]
    $todo ++= $d.propagate
  }
  $done
}


# absolute directories of one exports field (libDirs, includeDirs, …) across dependencies, in
# their `dev` trees
export def dep-dirs [deps: list<record<name: string, dev: string>>, field: string]: nothing -> list<string> {
  $deps | each {|d| $d | get $field | each {|rel| $"($d.dev)/($rel)" } } | flatten
}

# store paths -> {root}/{store} templates launch expands. Windows Nix spells the store dir with
# backslashes, and paths that went through `path expand` there have them too
export def storerel [p: string, out: string]: nothing -> string {
  let slashed = {|s| $s | str replace -a '\' '/' }
  do $slashed $p | str replace -a (do $slashed $out) "{root}" | str replace -a (do $slashed $env.NIX_STORE) "{store}"
}

# exports.json: spec.exports over the defaults, exports = false: nothing to link against
export def write-exports [out: string, spec: record, platform: record, deps: list<record>]: nothing -> nothing {
  let none = {includeDirs: [], libDirs: [], libs: [], pkgconfigDirs: [], aclocalDirs: []}
  let own = (if $spec.exports? == false { $none } else { $spec.exports? | default {} })
  let exports = (exports-of $out | upsert libs (linkable-libs $platform $"($out)/lib") | merge $own | upsert name $spec.name | reject out)
  let exports = ($exports | update propagate { $in ++ (required-deps $out $deps $exports) | uniq })
  let exports = (if ($exports.dllDirs | is-empty) { $exports | reject dllDirs } else { $exports | update dllDirs { each { storerel $in $out } } })
  $exports | to json | save -f $"($out)/exports.json"
}

# dependencies our .pc files (Requires) and cmake configs (find_dependency) name: a consumer
# needs those on its search paths too. Names no dependency provides are optional backends
# (curl: GnuTLS) or our own sibling .pc files
def required-deps [out: string, deps: list<record>, exports: record]: nothing -> list<string> {
  let grep = {|glob, re| files $glob | each {|f| open --raw $f | parse -r $re | get r } | flatten }
  let pc = ($exports.pkgconfigDirs | each {|d| do $grep $"($out)/($d)/*.pc" '(?m)^Requires(?:\.private)?:[ \t]*(?<r>.*)' } | flatten
    | split row -r '[,\s]+' | where { $in =~ '^[A-Za-z_][\w.+-]*$' } | each { $"($in).pc" | str lowercase })
  let cm = (do $grep $"($out)/lib/cmake/**/*.cmake" 'find_dependency\s*\(\s*(?<r>[\w-]+)' | str lowercase)
  let devs = ($deps.dev | where { $in != $out })
  if ($devs | is-empty) or ($pc ++ $cm | is-empty) { return [] }
  # <dev>/{lib,share}/pkgconfig/<name>.pc and <dev>/{lib,share}/cmake/<Name>, one find over all deps
  let provided = (^find ...$devs -mindepth 3 -maxdepth 3 "(" -path "*/pkgconfig/*.pc" -o -path "*/cmake/*" ")" | lines
    | each {|p| {name: ($p | path basename | str lowercase), dev: ($p | path dirname -n 3)} })
  let slashed = {|s| $s | str replace -a '\' '/' }
  let hit = ($provided | where name in ($pc ++ $cm) | get dev | each { do $slashed $in } | uniq)
  # what propagates is each one's `out`, the path an `out` may refer to (split-dev maps it back)
  $deps | where { (do $slashed $in.dev) in $hit } | get root | uniq | sort
}
