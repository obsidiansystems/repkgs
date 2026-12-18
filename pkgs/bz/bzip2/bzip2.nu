use core.nu *

# the Makefile builds libbz2.a only. For the msvc ABI: bz2.dll with its import library bz2.lib
# (the names vcpkg uses, which CMake's FindBZip2 looks for), and the programs against it.
# The DLL CRT (/MD, as CMake builds use): the API passes FILE* across the DLL boundary
export def msvc []: nothing -> nothing {
  let c = (ctx)
  cd $c.src
  let flags = [-O2 -DNDEBUG -fms-runtime-lib=dll -D_CRT_SECURE_NO_WARNINGS -D_CRT_NONSTDC_NO_DEPRECATE]
  let lib = [blocksort huffman crctable randtable compress decompress bzlib]
  for s in $lib { x cc ...$flags -DBZ_EXPORT -c $"($s).c" -o $"($s).obj" }
  x cc -fms-runtime-lib=dll -shared -o bz2.dll ...($lib | each { $"($in).obj" }) -Wl,-implib:bz2.lib
  x cc ...$flags -o bzip2.exe bzip2.c bz2.lib
  x cc ...$flags -o bzip2recover.exe bzip2recover.c
  # for pkg-config users (meson's dependency('bzip2')), as distributions and vcpkg add one
  [
    $"prefix=($c.out | str replace -a '\' '/')" "libdir=${prefix}/lib" "includedir=${prefix}/include" ""
    "Name: bzip2" "Description: A file compression library" $"Version: ($c.spec.version)"
    "Libs: -L${libdir} -lbz2" "Cflags: -I${includedir}"
  ] | str join "\n" | save -f bzip2.pc
  # what `make test` checks
  for n in [1 2 3] {
    x ./bzip2.exe -d -k -f $"sample($n).bz2"
    x ./bzip2.exe -1 -k -f $"sample($n).ref"
    if (open --raw $"sample($n)") != (open --raw $"sample($n).ref") { error make { msg: $"sample($n) does not round-trip" } }
  }
}
