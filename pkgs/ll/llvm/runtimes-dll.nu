# Windows: the C++ runtime's DLLs alone (libc++.dll, libunwind.dll), what a program runs with.
# Launchers name this dir (builder/pe.nu), so a program's closure holds 2 MB, not the runtimes'
# headers and static libraries. A sysroot part after `runtimes`, which has the same DLLs
use ../../../bootstrap/lib.nu *

def main []: nothing -> nothing {
  mkdir $"($env.out)/bin"
  for d in (glob $"($env.runtimes | str replace -a '\' '/')/bin/*.dll") { cp $d $"($env.out)/bin/" }
}
