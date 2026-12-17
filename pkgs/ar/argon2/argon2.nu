use core.nu *

# the Makefile names its shared library the ELF and Darwin ways. For the msvc ABI: argon2.dll
# with its import library argon2.lib (argon2.h marks the API dllexport under _MSC_VER), the
# argon2 program, libargon2.pc as the Makefile writes it, and the Makefile's `test`
export def msvc []: nothing -> nothing {
  let c = (ctx)
  cd $c.src
  let flags = [-O2 -DNDEBUG -fms-runtime-lib=dll -D_CRT_SECURE_NO_WARNINGS -Iinclude -Isrc]
  let srcs = (open --raw Makefile | parse -r '(?m)^SRC = (.*)$' | get 0.capture0 | split row ' ' | compact -e) ++ [src/ref.c]
  for s in $srcs { x cc ...$flags -c $s -o ($s | str replace -r '\.c$' '.obj') }
  let objs = ($srcs | each { str replace -r '\.c$' '.obj' })
  x cc -fms-runtime-lib=dll -shared -o argon2.dll ...$objs -Wl,-implib:argon2.lib
  # run.c and test.c call internals the DLL does not export: against the objects, as the
  # Makefile links them. Those export the API too, and lld-link would write their import
  # library over argon2.lib
  x cc ...$flags -o argon2.exe src/run.c ...$objs -Wl,/noimplib
  x cc ...$flags -o test.exe src/test.c ...$objs -Wl,/noimplib
  x ./test.exe
  (open --raw libargon2.pc.in
    | str replace '@PREFIX@' ($c.out | str replace -a '\' '/') | str replace '@HOST_MULTIARCH@' lib | str replace '@INCLUDE@' include
    | str replace '@UPSTREAM_VER@' $c.spec.version | str replace ' @EXTRA_LIBS@' ''
    | save -f libargon2.pc)
}
