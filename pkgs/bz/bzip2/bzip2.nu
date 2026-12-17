use core.nu *

# the Makefile builds libbz2.a only. For the msvc ABI: bz2.dll with its import library bz2.lib
# (the names vcpkg uses, which CMake's FindBZip2 looks for), and the programs against it
export def msvc []: nothing -> nothing {
  let c = (ctx)
  cd $c.src
  let lib = [blocksort huffman crctable randtable compress decompress bzlib]
  for s in $lib { x cc -O2 -DNDEBUG -DBZ_EXPORT -D_CRT_SECURE_NO_WARNINGS -c $"($s).c" -o $"($s).obj" }
  x cc -shared -o bz2.dll ...($lib | each { $"($in).obj" }) -Wl,-implib:bz2.lib
  x cc -O2 -DNDEBUG -D_CRT_SECURE_NO_WARNINGS -o bzip2.exe bzip2.c bz2.lib
  x cc -O2 -DNDEBUG -D_CRT_SECURE_NO_WARNINGS -o bzip2recover.exe bzip2recover.c
}
