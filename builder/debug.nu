# The `debug` output: DWARF split off what was linked here. ELF by build-id, Mach-O as .dSYM by UUID
use core.nu *

# Moves the DWARF of every ELF jig linked here (marked by its package note) to `debug` under
# lib/debug/.build-id/, leaving .symtab and a .gnu_debuglink. Such a file with code but no
# DWARF means the build strips or drops -g: an error. Left alone: upstream binaries, copies
# from a dependency (already split), stubs whose .text is only crt glue (libpython3.so)
export def split-debug [out: path, debug: path, njobs: int, files: table]: nothing -> nothing {
  strip-archives $out ($files | where rel =~ '\.[ao]$')
  let elfs = (elf-table ($files | where size > 3072 and rel !~ '\.(a|o|rlib)$' | get path) $njobs)
  let stripped = ($elfs | where {|e| $e.ours and not $e.dwarf and not $e.split and $e.code })
  if ($stripped | is-not-empty) {
    error make {msg: $"debug: linked here but no DWARF: ($stripped.file | first 3 | path relative-to $out | str join ' '). The build strips or drops -g. Fix that, or debug = false"}
  }
  let foreign = ($elfs | where {|e| not $e.ours or $e.split })
  if ($foreign | is-not-empty) {
    note debug $"($foreign | length) ELF files not linked here left as they are \(($foreign.file | first 2 | path basename | str join ' ')…)"
  }
  let ours = ($elfs | where {|e| $e.ours and $e.dwarf and not $e.split })
  if ($ours | is-empty) { return }
  ^chmod u+w ...$ours.file
  # one build-id twice is one binary installed twice: one .debug serves both
  $ours | group-by id --to-table | par-each --threads $njobs {|g|
    let dbg = $"($debug)/lib/debug/.build-id/($g.id | str substring 0..<2)/($g.id | str substring 2..).debug"
    mkdir ($dbg | path dirname)
    ^llvm-objcopy --only-keep-debug $g.items.0.file $dbg
    for f in $g.items.file { ^llvm-objcopy --strip-debug $"--add-gnu-debuglink=($dbg)" $f }
  } | ignore
  note debug $"($ours.id | uniq | length) files, (du $debug | get 0.apparent)"
}

# objcopy fails on archives with non-object members (LTO bitcode, lib.rmeta): those keep DWARF
export def strip-archives [out: path, archives: table]: nothing -> nothing {
  if ($archives | is-empty) { return }
  # windows caps a command line at 32767 characters, and mlir installs hundreds of archives
  for c in ($archives.path | chunks 128) { ^chmod u+w ...$c }
  for f in $archives {
    if (^llvm-objcopy --strip-debug $f.path | complete).exit_code != 0 { note debug $"DWARF left in ($f.rel)" }
  }
}

# build-id, .debug_info and .gnu_debuglink presence per ELF, readelf batched and split at its "File:" headers
def elf-table [candidates: list<string>, njobs: int]: nothing -> table<file: string, id: any, ours: bool, dwarf: bool, split: bool, code: bool> {
  $candidates
  | where { is-elf $in }
  | chunks 64 | par-each --threads $njobs {|batch|
    let text = (^llvm-readelf -S -n ...$batch)
    let per_file = (if ($batch | length) == 1 { [$"($batch.0)\n($text)"] } else { $"\n($text)" | split row "\nFile: " | skip 1 })
    $per_file | each {|t|
      # 0xcafe1a7e: the FDO package note jig links in
      {file: ($t | lines | first), id: ($t | parse -r 'Build ID: ([0-9a-f]+)' | get -o capture0.0), ours: ($t | str contains "0xcafe1a7e")
        dwarf: ($t | str contains ".debug_info"), split: ($t | str contains ".gnu_debuglink")
        # under 0x100: crt glue only, which has no DWARF on some cpus
        code: (($t | parse -r '\] \.text\s+PROGBITS\s+[0-9a-f]+ [0-9a-f]+ ([0-9a-f]+)' | get -o capture0.0 | default "0" | "0x" + $in | into int) >= 0x100)}
    }
  } | flatten
}


# Mach-O: DWARF stays in the .o files, the binary has a debug map (N_OSO) naming them. dsymutil
# links it into lib/debug/<UUID>.dSYM while they exist. The map names /build and is stripped
export def split-debug-macho [out: path, debug: path, njobs: int, files: table]: nothing -> nothing {
  strip-archives $out ($files | where rel =~ '\.[ao]$')
  let machos = ($files | where size > 3072 and rel !~ '\.(a|o|rlib)$' | get path | where { is-macho $in })
  let ours = ($machos | par-each --threads $njobs {|f|
    if (^llvm-nm -ap $f | complete | get stdout | str contains " OSO ") {
      let uuid = (^llvm-objdump --macho --private-headers $f | parse -r 'uuid (?<u>[0-9A-F-]+)' | get -o u.0)
      if $uuid != null { {file: $f, uuid: $uuid} }
    }
  } | compact)
  if ($ours | is-empty) { return }
  ^chmod u+w ...$ours.file
  $ours | group-by uuid --to-table | par-each --threads $njobs {|g|
    let f = $g.items.0.file
    x dsymutil $f -o $"($debug)/lib/debug/($g.uuid).dSYM"
    # names the binary by absolute path
    rm -rf $"($debug)/lib/debug/($g.uuid).dSYM/Contents/Resources/Relocations"
    for b in $g.items.file { ^llvm-strip -S $b }
  } | ignore
  note debug $"($ours.uuid | uniq | length) files, (du $debug | get 0.apparent)"
}

# COFF: lld writes CodeView to a .pdb beside each .exe/.dll (env.nu's --pdb), and the binary
# names it by file name alone (pdbaltpath). The .pdbs move to `debug` at the same relative path:
# a debugger finds them with `debug`'s dirs on its symbol path. A binary with no .pdb beside it is
# noted, not an error: launchers, and upstream ones built without us.
# Most install steps copy the .exe/.dll and leave its .pdb in the build tree: that one is found
# there by the name and GUID the binary records. DWARF a binary still carries (linked without our
# flags) is stripped: it names the store dirs of whatever static libs went in
export def split-debug-coff [out: path, debug: path, files: table]: nothing -> nothing {
  strip-archives $out ($files | where rel =~ '\.(lib|obj|a)$')
  let pdbs = ($files | where rel =~ '(?i)\.pdb$')
  let bins = ($files | where rel =~ '(?i)\.(exe|dll|pyd)$')
  for p in $pdbs {
    let d = ($debug | path join $p.rel)
    mkdir ($d | path dirname)
    mv $p.path $d
  }
  let beside = ($pdbs.path | each { str lowercase })
  let lone = ($bins | where {|b| ($b.path | str replace -r '(?i)\.(exe|dll|pyd)$' '.pdb' | str lowercase) not-in $beside })
  let tree = (if ($lone | is-empty) { [] } else { files $"($env.NIX_BUILD_TOP)/**/*.pdb" })
  let found = ($lone | each {|b|
    let p = (build-pdb $b.path $tree)
    if $p != null {
      let d = ($debug | path join ($b.rel | path dirname) ($p | path basename))
      mkdir ($d | path dirname)
      cp $p $d
    }
    {rel: $b.rel, pdb: $p}
  })
  let missing = ($found | where pdb == null)
  if ($missing | is-not-empty) {
    note debug $"($missing | length) binaries with no .pdb \(($missing.rel | first 2 | path basename | str join ' ')…)"
  }
  let dwarf = ($bins | where {|b| ^llvm-objdump -h $b.path | str contains ' .debug_' })
  if ($dwarf | is-not-empty) {
    for b in $dwarf.path { ^llvm-strip --strip-debug $b }
    note debug $"DWARF stripped from ($dwarf | length) binaries \(($dwarf.rel | first 2 | path basename | str join ' ')…)"
  }
  note debug $"($pdbs | length) .pdb files installed, ($found | where pdb != null | length) from the build tree, (du $debug | get 0.apparent)"
}

# The .pdb lld wrote for `bin`, one of `tree`: named as the binary's CodeView record says, and
# holding its GUID (in the PDB info stream as stored: the first three fields little-endian, as
# llvm-readobj prints them swapped). null when the binary names none or no such file is there
def build-pdb [bin: path, tree: list<string>]: nothing -> any {
  let r = (^llvm-readobj --coff-debug-directory $bin | parse -r 'PDBGUID: \{(?<g>[0-9A-Fa-f-]+)\}\s+PDBAge: \S+\s+PDBFileName: (?<n>[^\r\n]*)')
  if ($r | is-empty) or ($r.0.n | str trim | is-empty) { return null }
  let name = ($r.0.n | str trim | path basename)
  let f = ($r.0.g | split row "-")
  let swap = {|h| $h | split chars | chunks 2 | each { str join } | reverse | str join }
  let guid = ([(do $swap $f.0) (do $swap $f.1) (do $swap $f.2) $f.3 $f.4] | str join | decode hex)
  $tree | where { ($in | path basename | str lowercase) == ($name | str lowercase) } | where { open --raw $in | into binary | bytes index-of $guid | $in >= 0 } | get -o 0
}
