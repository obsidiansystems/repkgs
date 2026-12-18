# The `cc` package for one platform: the jig binary (built once for the build machine by
# jig.nu, copied here so /proc/self/exe finds this etc/jig.json), the conf naming
# $env.sysroot and crt_interp.o. From here on packages just say `cc` / `c++`.
use ../../../bootstrap/lib.nu *

# absolute: `cc` must work with an empty PATH, and `clang` on PATH is the cache shim
def llvm-bin [name: string]: nothing -> string { $"($env.llvm)/bin/($name)" }

def lld []: nothing -> string { llvm-bin (target-profile).lld }

# What jig prepends for `cc` (flags) and additionally for `c++` (cxxflags). An SDK states its
# own in etc/cc/{flags,cxxflags} (bootstrap/lib.nu cc-facts, merged into the sysroot), SYSROOT
# and LLD standing for the final paths. A libc we built gets the ELF default: --sysroot, our
# compiler-rt, libunwind and libc++
def driver-flags [sysroot: string]: nothing -> record<flags: list<string>, cxxflags: list<string>> {
  let given = (cc-fact $sysroot flags)
  if $given == null {
    return {
      flags: ((ccflags | where { $in != "-unwindlib=none" }) ++ [-unwindlib=libunwind $"--ld-path=(lld)"])
      cxxflags: [-stdlib=libc++]
    }
  }
  let fill = {|w| $w | str replace -a SYSROOT $sysroot | str replace -a LLD (lld) }
  {
    flags: ((target) ++ ($given | each $fill))
    cxxflags: (cc-fact $sysroot cxxflags | default [] | each $fill)
  }
}

# The ELF link policy's parts: crt_interp.o (interp relative to the binary) and the same code as a
# flat blob for `formatelf --set-entry-stub` (builder/implant.nu). Returns the conf keys naming them.
def elf-policy [out: string, sysroot: string]: nothing -> record {
  # compile from cwd: the STT_FILE symbol would otherwise record a store path
  cp $env.crt_interp crt_interp.c
  let flags = [...(target) -O2 -fPIE -ffreestanding -nostdlib -nostdinc -fno-builtin -fno-stack-protector -fno-asynchronous-unwind-tables]
  x clang ...$flags -c crt_interp.c -o $"($out)/lib/crt_interp.o"
  x clang ...$flags -DRELOC_STUB -fno-jump-tables -fvisibility=hidden -c crt_interp.c -o reloc_stub.o
  [
    "SECTIONS {"
    "  . = 0;"
    "  .text : { KEEP(*(.text.header)) *(.text.entry) *(.text .text.* .rodata .rodata.*) }"
    "  /DISCARD/ : { *(.dynsym .dynstr .hash .gnu.hash .dynamic .interp .comment .note.* .eh_frame*) }"
    "}"
  ] | str join "\n" | save stub.ld
  x (lld) -pie --no-dynamic-linker -e __reloc_start -T stub.ld reloc_stub.o -o reloc_stub.elf
  x llvm-objcopy -O binary -j .text reloc_stub.elf $"($out)/lib/reloc_stub.bin"
  {libc: $sysroot, interp: $env.interp, crt: $"($out)/lib/crt_interp.o", runtimes: $"($sysroot)/lib"}
}

# hello.c and hello.cc through the finished wrapper. Run only when the target is the build machine
def smoke-test [out: string]: nothing -> nothing {
  let exe = (target-profile).exe
  "#include <stdio.h>\nint main(void) { puts(\"cc ok\"); }\n" | save -f hello.c
  "#include <print>\nint main() { std::println(\"c++ ok\"); }\n" | save -f hello.cc
  x $"($out)/bin/cc" hello.c -o $"hello($exe)"
  x $"($out)/bin/c++" -std=c++23 hello.cc -o $"hello++($exe)"
  if $env.os == "linux" and $env.cpu == $nu.os-info.arch { note hello $"(x ./hello)(x ./hello++)" }
}

# a build-machine program: the native cc builds it when the target is another (msvc). `tool` is
# an llvm tool by name, or with --exe a program by its path
def shim [out: string, name: string, tool: string, args: string, --exe]: nothing -> nothing {
  let cc = (if "native" in $env { [$"($env.native)/bin/cc.exe"] } else { [clang ...(ccflags)] })
  let program = (if $exe { $tool | str replace -a '\' '/' } else { $"(llvm-bin $tool).exe" })
  x ($cc | first) ...($cc | skip 1) -O2 $"-DTOOL=\"($program)\"" $"-DARGS=\"($args | str replace -a '"' '\"')\"" $env.shim -o $"($out)/bin/($name).exe"
}

# A windows build machine has no jig yet: cc-shim.c runs clang with etc/<name>.cfg instead.
# Without libc++ in the sysroot (no runtimes on windows yet) there is no libunwind either
def shim-cc [out: string, sysroot: string]: nothing -> nothing {
  let d = (driver-flags $sysroot)
  let unwind = (if ($"($sysroot)/lib/libunwind.a" | path exists) { [-unwindlib=libunwind] } else { [-unwindlib=none] })
  let flags = [$"-isystem($out)/include"] ++ ($d.flags | where { $in !~ '^-unwindlib=' }) ++ $unwind
  for c in [{name: cc, clang: clang, extra: []} {name: "c++", clang: "clang++", extra: $d.cxxflags}] {
    let cfg = $"($out)/etc/($c.name).cfg"
    $flags ++ $c.extra | str join "\n" | save $cfg
    # -no-canonical-prefixes counts only on clang's command line, not in the config file
    shim $out $c.name $c.clang $"-no-canonical-prefixes \"--config=($cfg)\""
  }
  let p = (target-profile)
  if "bfd" in $p {
    cp $"($out)/bin/cc.exe" $"($out)/bin/gcc.exe"
    cp $"($out)/bin/c++.exe" $"($out)/bin/g++.exe"
    # binutils that mingw build files call unprefixed, as on linux
    shim $out windres llvm-windres $"--target=($p.bfd) \"--preprocessor-arg=--sysroot=($sysroot)\""
    shim $out dlltool llvm-dlltool $"-m ($p.dlltoolMachine)"
    # windows finds a program's DLLs on PATH: what a build runs (configure probes, tests) gets the
    # C++ runtime from beside cc
    for d in (ls $"($sysroot)/bin/*.dll" | get name) { cp $d $"($out)/bin/" }
  }
  let members = (if ($"($sysroot)/roots" | path exists) { open --raw $"($sysroot)/roots" | str trim } else { "" })
  $"($sysroot) ($env.llvm) ($members)\n" | save $"($out)/etc/roots"
}

def main []: nothing -> nothing {
  let out = $env.out
  let sysroot = $env.sysroot
  mkdir $"($out)/bin" $"($out)/lib" $"($out)/etc" $"($out)/include"
  # reloc.h: compiled-in dirs relative to the binary, reloc_self.h its per-OS half
  cp $"($env.reloc)/reloc.h" $"($out)/include/reloc.h"
  cp $"($env.reloc)/reloc_self_($env.os).h" $"($out)/include/reloc_self.h"
  cd $env.NIX_BUILD_TOP
  if "prebuilt" not-in $env {
    shim-cc $out $sysroot
    # CC_FOR_BUILD when cross (msvc): the native cc under -build names, as jig's symlinks are elsewhere
    if "native" in $env { for n in [cc c++] { shim $out $"($n)-build" $"($env.native)/bin/($n).exe" "" --exe } }
    "#include <stdio.h>\nint main(void) { puts(\"cc ok\"); }\n" | save -f hello.c
    x $"($out)/bin/cc.exe" hello.c -o hello.exe
    note hello (^./hello.exe | str trim)
    return
  }

  # bin/: jig under every name a build system may call. No `clang` alias: that name keeps meaning
  # the raw seed compiler, which bootstrap recipes drive themselves
  # the build machine's OS, not the target's: a Linux machine cross-compiling to windows-gnu runs
  # its own jig, symlinks and `#!/bin/sh` scripts
  let win = ($nu.os-info.name == "windows")
  let names = [cc c++ gcc g++ reloc-fixup gocacheprog rustcwrap]
  if $win {
    # copies: a symlink needs a privilege there, and jig finds its conf from its own path
    cp $"($env.prebuilt)/bin/jig.exe" $"($out)/bin/jig.exe"
    for n in $names { cp $"($out)/bin/jig.exe" $"($out)/bin/($n).exe" }
  } else {
    cp $"($env.prebuilt)/bin/jig" $"($out)/bin/jig"
    for n in $names { x ln -s jig $"($out)/bin/($n)" }
  }
  # lld picks its personality from argv[0], and "ld" means ELF: spell the target out where it differs
  let p = (target-profile)
  let ldargs = (if $p.ldFlavor != null { $"(llvm-bin lld) -flavor ($p.ldFlavor)" } else if "ldEmulation" in $p { $"(lld) -m ($p.ldEmulation)" })
  if $win {
    # no sh to run a script: the cc-shim, as for a cc without jig
    shim $out ld $p.lld $"-m ($p.ldEmulation)"
  } else if $ldargs == null { x ln -s (lld) $"($out)/bin/ld" } else {
    $"#!/bin/sh\nexec ($ldargs) \"$@\"\n" | save $"($out)/bin/ld"
    chmod +x $"($out)/bin/ld"
  }
  # binutils that mingw build files call unprefixed and that need the target spelled out
  if "bfd" in $p and $win {
    shim $out windres llvm-windres $"--target=($p.bfd) \"--preprocessor-arg=--sysroot=($sysroot)\""
    shim $out dlltool llvm-dlltool $"-m ($p.dlltoolMachine)"
    # windows finds a program's DLLs on PATH: what a build runs gets the C++ runtime from beside cc
    for d in (ls $"($sysroot)/bin/*.dll" | get name) { cp $d $"($out)/bin/" }
  } else if "bfd" in $p {
    $"#!/bin/sh\nexec (llvm-bin llvm-windres) --target=($p.bfd) --preprocessor-arg=--sysroot=($sysroot) \"$@\"\n" | save $"($out)/bin/windres"
    $"#!/bin/sh\nexec (llvm-bin llvm-dlltool) -m ($p.dlltoolMachine) \"$@\"\n" | save $"($out)/bin/dlltool"
    chmod +x $"($out)/bin/windres" $"($out)/bin/dlltool"
  }
  # CC_FOR_BUILD when cross: jig locates its conf via /proc/self/exe, so symlinks to the native cc suffice
  if "native" in $env { for n in [cc c++] { x ln -s $"($env.native)/bin/($n)" $"($out)/bin/($n)-build" } }

  # etc/roots: store dirs a depfile can name (sysroot members, clang's resource headers). builder/core.nu
  # hands them to the content-identity compile cache as JIG_STORE_ROOTS
  let members = (if ($"($sysroot)/roots" | path exists) { open --raw $"($sysroot)/roots" | str trim } else { "" })
  $"($sysroot) ($env.llvm) ($members)\n" | save $"($out)/etc/roots"

  # etc/jig.json (pkgs/ji/jig/src/driver.h)
  let d = (driver-flags $sysroot)
  # -B: `cc -print-prog-name=ld` (libtool's with_gnu_ld probe) answers bin/ld, the target's lld
  # flavour, not the ELF ld.lld beside our clang
  let conf = {
    cc: (llvm-bin clang)
    binfmt: $env.binfmt
    flags: ([$"-B($out)/bin" $"-isystem($out)/include"] ++ $d.flags)
    cxxflags: $d.cxxflags
    # the sysroot's members too (mingw-w64, runtimes, compiler-rt): their headers are reached
    # through their own store paths, which would otherwise land in __FILE__ and debug info
    prefix-map: ([$"($sysroot)=/sysroot" $"($out)=/cc"] ++ ($members | split row " " | compact -e | each {|m| $"($m)=/sysroot/($m | path basename | str substring 33..)" }))
  }
  let policy = (if $env.binfmt == "elf" { elf-policy $out $sysroot } else { {} })
  $conf | merge $policy | save $"($out)/etc/jig.json"

  smoke-test $out
}
