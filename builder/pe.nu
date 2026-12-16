# PE has no RUNPATH: bin/foo.exe is a *copy* of launch.exe, the record's
# PATH names the store dirs holding its DLLs (also the reference Nix sees). The program itself moves
# to bin/.real/foo.exe, keeping its name: the loader names a process after the file it was started
# from, and LLVM's multi-call tools (ld.lld, clang++) pick their personality from that, not argv[0].

use core.nu *

# a DLL the OS provides: the toolchain has an import library for it (mingw lib/, SDK um/, ucrtbase under ucrt/)
def system-dll [sysroot: string, n: string]: nothing -> bool {
  let stem = ($n | str replace -r '\.dll$' "")
  $n =~ '^(api-ms-win-|ext-ms-)' or ($"($sysroot)/lib/lib($stem).a" | path exists) or (files $"($sysroot)/sdk/lib/*/{um,ucrt}/*/($stem).lib" | is-not-empty)
}

# lowercased, delay-loaded ones (probed at run time, optional) left out
def imports [f: path]: nothing -> list<string> {
  ^llvm-readobj --coff-imports $f | parse -r '(?m)^\s*Import \{\s*Name: (?<n>\S+)' | get n | str lowercase
}

# One PATH for the package: every dir, own or a dependency's, holding a DLL that any of our PEs
# imports, plus what those dependencies recorded for *their* DLLs (dllDirs, transitively filled).
# An import found nowhere and not in the OS is an undeclared dependency: an error now, not at run time
export def main [c: record, renv: record]: nothing -> nothing {
  # the closure: linking libgit2 through pkg-config also links its Requires, libssh2
  let deps = $c.deps.root
  # dirs are compared as `path expand` spells them, as the DLL hits below are: the build dir may
  # be named another way (an 8.3 short TEMP), making the package's own dir look like another's
  let norm = {|p| $p | path expand | str replace -a '\' '/' }
  let out = (do $norm $c.out)
  let pes = (files $"($c.out)/**/*.{exe,dll,pyd}")
  let exports = ($deps | each { exports-of $in })
  # the toolchain's runtime DLLs (libc++, libunwind) count like a dependency's, by their real dir:
  # the member package that holds them, named in the sysroot's roots file: the last that does, as in
  # the sysroot's merge (runtimes-dll, the DLLs alone, after runtimes). The sysroot's bin/ holds
  # copies, and with them its headers and import libraries
  let roots = $"($c.platform.sysroot)/roots"
  let members = (if ($roots | path exists) { open --raw $roots | str trim | split row " " | compact -e } else { [] })
  let runtime = ($members | reverse | each { $"($in)/bin" }) ++ [$"($c.platform.sysroot)/bin"]
  let dirs = (($pes | path dirname) ++ ($deps | each {|d| [$"($d)/bin" $"($d)/lib"] } | flatten) ++ $runtime | uniq | where { path exists })
  let has = ($dirs | each {|d| {d: $d, dlls: (ls -l $d | update name { path basename | str lowercase })} })
  let need = ($pes | each { imports $in } | flatten | uniq | each {|n|
    let hit = ($has | each {|h| $h.dlls | where name == $n | each {|e| $h.d | path join ($e.target? | default $n) | path expand | path dirname | str replace -a '\' '/' } } | flatten | get -o 0)
    if $hit == null and not (system-dll $c.platform.sysroot $n) {
      error make {msg: $"($n) is imported but neither the package, a dependency nor the OS provides it"}
    }
    $hit
  } | compact) ++ ($exports.dllDirs | flatten) | uniq
  let foreign = ($need | where { not ($in | str starts-with $out) })
  # an alias of one of our programs (nix-store.exe -> nix.exe, git-core's git-*.exe -> bin/git.exe)
  # stays a link, and so comes to name that program's launcher: launch resolves the invoked path,
  # links included, to find the record, and passes the alias as argv0, by which multi-call programs
  # pick what to be. An alias of another package's program becomes a copy, made before anything
  # here is moved aside
  let links = ($pes | where { ($in ends-with .exe) and ($in | path type) == symlink })
  let ours = ($links | where { do $norm $in | str starts-with $"($out)/" })
  for f in ($links | where { $in not-in $ours }) {
    ^cp -L $f $"($f).tmp"
    ^mv -f $"($f).tmp" $f
  }
  let exes = ($pes | where { ($in ends-with .exe) and $in not-in $ours })
  for f in $exes {
    let dir = ($f | path dirname)
    let ndir = (do $norm $dir)
    let path = ($need | where { $in != $ndir } | each { storerel $in $out }) ++ ($renv.PATH?.prepend? | default [])
    if ($path | is-empty) and ($renv | is-empty) { continue }
    let rel = ($f | path relative-to $c.out)
    mkdir $"($dir)/.real"
    mv $f $"($dir)/.real/($f | path basename)"
    # out of its own dir the program no longer finds the package's DLLs beside it: that dir goes
    # on PATH as well, first, though the loader searches it only after System32
    let own = (if $ndir in $need { [(storerel $ndir $out)] } else { [] })
    # argv0 as invoked, for programs that read their name from the command line
    # launch takes {root} to be its own dir's parent unless told how deep it is (libexec/git-core)
    let depth = ($rel | path dirname | path split | length)
    {env: ($renv | upsert PATH {prepend: ($own ++ $path)}), program: $"{root}/($rel | path dirname)/.real/($rel | path basename)", argv0: "{argv0}"}
    | if $depth == 1 { $in } else { insert depth $depth }
    | to json -r | save -f $"($dir)/.($f | path basename).launch"
    cp $c.platform.launch $f
    note launcher $"($rel): PATH += ($foreign | each { path dirname | path basename } | str join ' ')"
  }
  if ($foreign | is-not-empty) {
    let f = $"($c.out)/exports.json"
    (if ($f | path exists) { open $f } else { {} }) | upsert dllDirs $foreign | to json | save -f $f
  }
}
