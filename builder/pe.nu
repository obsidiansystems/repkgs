# PE has no RUNPATH, and PATH is for what the OS provides: every DLL a PE imports that is not the
# OS's sits beside it, the package's own as the file, another store object's as a link to it. The
# loader looks in the directory a program was *started* from, which for one started through a
# link (a profile's bin, git-core's aliases) is the link's: a profile's bin is links to the
# packages' bin entries, these DLL links among them, and an alias in another dir of the package
# gets the DLLs linked beside it too. A DLL loaded through a link is named by the link's path
# (perl finds lib/ from perl540.dll's), so programs stay beside their package's DLLs: a package's
# own DLL is linked only into another of its dirs (bin/.real, libexec/git-core).
# A program that needs runtime env moves to bin/.real/foo.exe, keeping its name (the loader names
# a process after the file, LLVM's multi-call tools pick their personality from that), behind
# bin/foo.exe, a copy of launch.exe, which sets the env and starts it by its real path.

use core.nu *

# a DLL the OS provides: the toolchain has an import library for it (mingw lib/, SDK um/, ucrtbase under ucrt/).
# A .drv is a DLL too (winspool.drv, the print spooler's), its import library named by the stem
# just the same (winspool.lib). Some System32 DLLs have no import library, so are listed:
# - msvcrt.dll, Windows' own C runtime (a KnownDLL): MSVC links against vcruntime and the UCRT
#   instead, but upstream binaries built with other toolchains (mingw) import it;
# - bcryptprimitives.dll, the CNG primitives under bcrypt.dll, which Rust's std imports
#   directly (raw-dylib) for ProcessPrng, its random numbers, since Rust 1.78.
# - combase.dll, COM's base, which Rust crates built on `windows-sys` import by name
#   (raw-dylib): fd does.
# A curated list, not a look at the build machine's System32: a cross build has none, and the
# answer should not depend on the machine.
const SYSTEM_DLLS_WITHOUT_IMPORT_LIBRARY = [msvcrt.dll bcryptprimitives.dll combase.dll]
def system-dll [sysroot: string, n: string]: nothing -> bool {
  let stem = ($n | str replace -r '\.(dll|drv)$' "")
  $n =~ '^(api-ms-win-|ext-ms-)' or $n in $SYSTEM_DLLS_WITHOUT_IMPORT_LIBRARY or ($"($sysroot)/lib/lib($stem).a" | path exists) or (files $"($sysroot)/sdk/lib/*/{um,ucrt}/*/($stem).lib" | is-not-empty)
}

# lowercased, delay-loaded ones (probed at run time, optional) left out
def imports [f: path]: nothing -> list<string> {
  ^llvm-readobj --coff-imports $f | parse -r '(?m)^\s*Import \{\s*Name: (?<n>\S+)' | get n | str lowercase
}

# `to` relative to the directory `from`, both absolute with forward slashes
def relpath [from: string, to: string]: nothing -> string {
  let f = ($from | split row "/" | compact -e)
  let t = ($to | split row "/" | compact -e)
  let common = ($f | zip $t | take while { ($in.0 | str lowercase) == ($in.1 | str lowercase) } | length)
  $f | skip $common | each { ".." } | append ($t | skip $common) | str join "/"
}

# An import found nowhere and not in the OS is an undeclared dependency: an error now, not at run
# time. Afterwards every PE is checked to have each of its non-OS imports beside it
export def main [c: record, renv: record]: nothing -> nothing {
  # the closure: linking libgit2 through pkg-config also links its Requires, libssh2
  let deps = $c.deps.root
  # paths are compared as `path expand` spells them, slashes forward: the build dir may be named
  # another way (an 8.3 short TEMP), making the package's own files look like another's
  let norm = {|p| $p | path expand | str replace -a '\' '/' }
  let out = (do $norm $c.out)
  let dest = ((attrs).outputs.out | str replace -a '\' '/')
  let sysroot = $c.platform.sysroot
  let exports = ($deps | each { exports-of $in })
  # the toolchain's runtime DLLs (libc++, libunwind) count like a dependency's, by their real dir:
  # the member package that holds them, named in the sysroot's roots file: the last that does, as in
  # the sysroot's merge (runtimes-dll, the DLLs alone, after runtimes). The sysroot's bin/ holds
  # copies, and with them its headers and import libraries
  let roots = $"($sysroot)/roots"
  let members = (if ($roots | path exists) { open --raw $roots | str trim | split row " " | compact -e } else { [] })
  let runtime = ($members | reverse | each { $"($in)/bin" }) ++ [$"($sysroot)/bin"]
  # an alias of one of our programs (nix-store.exe -> nix.exe, git-core's git-*.exe -> bin/git.exe)
  # stays a link, and so comes to name that program's launcher (launch resolves the invoked path
  # and passes the alias as argv0, by which multi-call programs pick what to be). An alias of
  # another package's program becomes a copy, made before anything here is moved aside
  let pes0 = (files $"($c.out)/**/*.{exe,dll,pyd}")
  let links = ($pes0 | where { ($in | path type) == symlink })
  let ours = ($links | where { do $norm $in | str starts-with $"($out)/" })
  for f in ($links | where { $in not-in $ours }) {
    ^cp -L $f $"($f).tmp"
    ^mv -f $"($f).tmp" $f
  }
  let pes = ($pes0 | where { $in not-in $ours })
  # where each DLL name is: the package's own dirs first, then the dependencies', their recorded
  # DLL dirs (what *their* DLLs import), the toolchain's runtime. A Python extension module is a
  # DLL too, and one may import another by name (pywin32's axdebug.pyd imports axscript.pyd)
  let dirs = (($pes | path dirname) ++ ($deps | each {|d| [$"($d)/bin" $"($d)/lib"] } | flatten) ++ ($exports.dllDirs | flatten) ++ $runtime | uniq | where { path exists })
  let has = ($dirs | each {|d| {d: $d, dlls: (ls -l $d | where name =~ '(?i)\.(dll|pyd)$' | update name { path basename | str lowercase })} })
  let locate = {|n|
    $has | each {|h| $h.dlls | where name == $n | each {|e| $h.d | path join ($e.target? | default $n) | do $norm $in } } | flatten | get -o 0
  }
  # name -> real file, for every non-OS DLL our PEs import, transitively
  mut found = []
  mut todo = ($pes | each { imports $in } | flatten | uniq)
  while ($todo | is-not-empty) {
    let n = ($todo | first)
    $todo = ($todo | skip 1)
    if $n in ($found | get -o n | default []) { continue }
    if (system-dll $sysroot $n) { $found ++= [{n: $n, f: null}]; continue }
    let f = (do $locate $n)
    if $f == null { error make {msg: $"($n) is imported but neither the package, a dependency nor the OS provides it"} }
    $found ++= [{n: $n, f: $f}]
    $todo ++= (imports $f)
  }
  let found = $found
  let file = {|n| $found | where n == $n | get -o 0.f }
  # one PE's non-OS DLLs, transitively
  let closure = {|f|
    mut seen = []
    mut q = (imports $f)
    while ($q | is-not-empty) {
      let n = ($q | first)
      $q = ($q | skip 1)
      if $n in $seen or (do $file $n) == null { continue }
      $seen ++= [$n]
      $q ++= (imports (do $file $n))
    }
    $seen
  }
  # a program stays where it is, its DLLs beside it. Only one that needs runtime env from its
  # dependencies' exports moves aside behind a launcher (the env is the launcher's to set)
  let exes = ($pes | where { $in ends-with .exe })
  let moved = ($exes | each {|f|
    let need = (do $closure $f)
    if ($renv | is-empty) { return {file: $f, orig: $f, need: $need} }
    let dir = ($f | path dirname)
    let rel = ($f | path relative-to $c.out)
    mkdir $"($dir)/.real"
    let real = $"($dir)/.real/($f | path basename)"
    mv $f $real
    # launch takes {root} to be its own dir's parent unless told how deep it is (libexec/git-core)
    let depth = ($rel | path dirname | path split | length)
    {program: $"{root}/($rel | path dirname)/.real/($rel | path basename)", argv0: "{argv0}", env: $renv}
    | if $depth == 1 { $in } else { insert depth $depth }
    | to json -r | save -f $"($dir)/.($f | path basename).launch"
    cp $c.platform.launch $f
    {file: $real, orig: $f, need: $need}
  })
  let libs = ($pes | where { not ($in ends-with .exe) } | each {|f| {file: $f, need: (do $closure $f)} })
  # an alias in another dir (git-core's git-*.exe -> bin/git.exe) is started from there: the
  # loader looks beside the alias, so the DLLs go there too
  let aliases = ($ours | each {|a|
    let t = ($a | path expand)
    let m = ($moved | where { (do $norm $in.orig) == (do $norm $t) } | get -o 0)
    {file: $a, need: (if $m == null { [] } else { $m.need })}
  })
  # each DLL linked beside whatever needs it: relative, as the tree will be at $dest
  for g in ($moved ++ $libs ++ $aliases | insert dir { $in.file | path dirname } | group-by dir --to-table) {
    let dir = $g.dir
    let ndir = (do $norm $dir)
    let at = ($ndir | str replace $out $dest)
    for n in ($g.items.need | flatten | uniq) {
      let f = (do $file $n)
      if ($f | path dirname | str lowercase) == ($ndir | str lowercase) { continue }
      let name = ($f | path basename)
      if ($"($dir)/($name)" | path exists -n) { continue }
      let target = (relpath $at ($f | str replace $out $dest))
      ^ln -s $target $"($dir)/($name)"
    }
  }
  let foreign = ($found.f? | default [] | compact | where { not ($in | str starts-with $"($out)/") } | path dirname | uniq)
  let linked = ($moved ++ $libs | where { $in.need | is-not-empty })
  if ($linked | is-not-empty) {
    note dlls $"($linked | length) PEs, ($found.f? | default [] | compact | length) DLLs linked beside them from ($foreign | each { path dirname | path basename } | uniq | str join ' ')"
  }
  # the check: every non-OS import beside its PE, a link followed as it will resolve at $dest
  # (one to another store object does not from the build's prefix)
  let beside = {|dir, n|
    let p = $"($dir)/($n)"
    if ($p | path type) != symlink { return ($p | path exists) }
    let at = (do $norm $dir | str replace $out $dest)
    let t = (^readlink $p | str trim | str replace -a '\' '/')
    let r = ($at | path join $t | path expand -n | str replace -a '\' '/')
    $r | str replace $dest $out | path exists
  }
  let missing = ($moved ++ $libs | each {|p|
    let dir = ($p.file | path dirname)
    imports $p.file | where { (do $file $in) != null } | where {|n| not (do $beside $dir $n) } | each {|n| $"($p.file | path relative-to $c.out): ($n)" }
  } | flatten)
  if ($missing | is-not-empty) {
    error make {msg: $"DLLs not beside the PE importing them: ($missing | first 5 | str join ', ')"}
  }
  # dependents find these DLLs' own imports through dllDirs (version-check links them beside a copy)
  if ($foreign | is-not-empty) {
    let f = $"($c.out)/exports.json"
    (if ($f | path exists) { open $f } else { {} }) | upsert dllDirs $foreign | to json | save -f $f
  }
}
