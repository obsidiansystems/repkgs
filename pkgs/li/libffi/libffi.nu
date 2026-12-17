use core.nu *

# What configure would make for x86_64 Windows with MSVC's ABI: ffi.h from its template, a
# fficonfig.h, the sources configure.host lists for X86_WIN64 (win64.S, GNU syntax, which
# clang assembles for COFF too), linked as libffi-8.dll with its import library
export def msvc []: nothing -> nothing {
  let c = (ctx)
  cd $c.src
  let v = ($c.spec.version | split row "." | each { into int })
  let gen = $"($c.build)/include"
  mkdir $gen
  open --raw include/ffi.h.in
  | str replace -a "@VERSION@" $c.spec.version
  | str replace -a "@TARGET@" X86_WIN64
  # long double is double under MSVC's ABI
  | str replace -a "@HAVE_LONG_DOUBLE@" "0"
  | str replace -a "@FFI_EXEC_TRAMPOLINE_TABLE@" "0"
  | str replace -a "@FFI_VERSION_STRING@" $c.spec.version
  | str replace -a "@FFI_VERSION_NUMBER@" ($v.0 * 10000 + $v.1 * 100 + $v.2 | into string)
  | save -f $"($gen)/ffi.h"
  cp src/x86/ffitarget.h $gen
  let defs = {
    HAVE_INTTYPES_H: 1, HAVE_MEMCPY: 1, HAVE_STDINT_H: 1, HAVE_STDIO_H: 1, HAVE_STDLIB_H: 1
    HAVE_STRING_H: 1, HAVE_SYS_STAT_H: 1, HAVE_SYS_TYPES_H: 1, STDC_HEADERS: 1
    SIZEOF_DOUBLE: 8, SIZEOF_LONG_DOUBLE: 8, SIZEOF_SIZE_T: 8
    PACKAGE: '"libffi"', PACKAGE_NAME: '"libffi"', VERSION: $'"($c.spec.version)"', PACKAGE_VERSION: $'"($c.spec.version)"'
  }
  $defs | items {|k, val| [$k $val] } | reduce -f (open --raw fficonfig.h.in) {|kv, t| $t | str replace $"#undef ($kv.0)\n" $"#define ($kv.0) ($kv.1)\n" }
  | save -f $"($gen)/fficonfig.h"
  let flags = [-O2 -DNDEBUG -DFFI_BUILDING_DLL $"-I($gen)" -Iinclude -Isrc/x86]
  let srcs = [src/prep_cif.c src/types.c src/raw_api.c src/java_raw_api.c src/closures.c src/tramp.c src/x86/ffiw64.c src/x86/win64.S]
  let objs = ($srcs | each {|s|
    let o = $"($c.build)/($s | path parse | get stem).o"
    x cc ...$flags -c $s -o $o
    $o
  })
  x cc -shared -o $"($c.build)/libffi-8.dll" ...$objs $"-Wl,-implib:($c.build)/libffi-8.lib"
  mkdir $"($c.out)/bin" $"($c.out)/lib" $"($c.out)/include"
  cp $"($c.build)/libffi-8.dll" $"($c.out)/bin/"
  cp $"($c.build)/libffi-8.lib" $"($c.out)/lib/"
  cp $"($gen)/ffi.h" $"($gen)/ffitarget.h" $"($c.out)/include/"
}
