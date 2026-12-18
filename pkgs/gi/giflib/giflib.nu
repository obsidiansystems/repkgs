use core.nu *

# the Makefile links the shared library the ELF and Darwin ways only, and nothing in giflib marks
# its API for export: for the msvc ABI a static gif.lib (what CMake's FindGIF looks for), built
# against the DLL CRT like everything else, and no utilities
export def msvc []: nothing -> nothing {
  let c = (ctx)
  cd $c.src
  let srcs = (open --raw Makefile | parse -r '(?ms)^SOURCES = (.*?[^\\])$' | get 0.capture0 | str replace -a '\' ' ' | split row -r '\s+' | compact -e)
  for s in $srcs { x cc -O2 -DNDEBUG -fms-runtime-lib=dll -D_CRT_SECURE_NO_WARNINGS -D_CRT_NONSTDC_NO_DEPRECATE -c $s -o ($s | str replace .c .obj) }
  x llvm-ar rcs gif.lib ...($srcs | each { str replace .c .obj })
}
