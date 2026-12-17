use core.nu *

# configure does not know the msvc ABI and the Visual Studio solution builds its data with nmake:
# what the solution's projects compile (their sources.txt, their defines), linked with clang:
# icuuc, icuin and icuio DLLs with upstream's Windows names, and the data DLL made the way
# makedata.mak does, from the prebuilt icudt*l.dat by genccode, which the stub data runs here
export def build []: nothing -> nothing {
  let c = (ctx)
  let major = ($c.spec.version | split row . | first)
  cd $"($c.src)/source"
  let base = [-O2 -DNDEBUG -fms-runtime-lib=dll -DWIN32 -DWIN64 -DWINVER=0x0601 -D_WIN32_WINNT=0x0601
    -D_CRT_SECURE_NO_DEPRECATE -D_HAS_EXCEPTIONS=0 -Icommon -Wno-deprecated-declarations]
  let compile = {|dir: string, flags: list<string>|
    let srcs = (open --raw $"($dir)/sources.txt" | lines | str trim | compact -e)
    $srcs | par-each --threads $c.njobs {|s|
      let std = (if ($s | str ends-with .c) { [-std=c11] } else { [-std=c++17] })
      let o = $"($dir)/($s | path parse | get stem).obj"
      x cc ...$base ...$std ...$flags -c $"($dir)/($s)" -o $o
      $o
    }
  }
  let dll = {|name: string, implib: string, objs: list<string>, libs: list<string>|
    x cc -fms-runtime-lib=dll -shared -o $"($name).dll" ...$objs ...$libs $"-Wl,-implib:($implib).lib"
  }
  mkdir out
  let stub = (do $compile stubdata [-DSTUBDATA_BUILD])
  do $dll $"out/icudt($major)" out/icudt $stub []
  let uc = (do $compile common [-DU_COMMON_IMPLEMENTATION -DU_ATTRIBUTE_DEPRECATED= -DU_PLATFORM_USES_ONLY_WIN32_API=1])
  do $dll $"out/icuuc($major)" out/icuuc $uc [out/icudt.lib -ladvapi32 -luser32]
  let i18n = (do $compile i18n [-DU_I18N_IMPLEMENTATION -DU_ATTRIBUTE_DEPRECATED= -Ii18n])
  do $dll $"out/icuin($major)" out/icuin $i18n [out/icuuc.lib]
  let io = (do $compile io [-DU_IO_IMPLEMENTATION -Ii18n])
  do $dll $"out/icuio($major)" out/icuio $io [out/icuuc.lib out/icuin.lib]
  # genccode against toolutil's objects, as a program, which then exports toolutil's API: no implib
  let tu = (do $compile tools/toolutil [-DU_TOOLUTIL_IMPLEMENTATION -Ii18n])
  let gc = (do $compile tools/genccode [-Itools/toolutil])
  x cc -fms-runtime-lib=dll -o out/genccode.exe ...$gc ...$tu out/icuuc.lib out/icuin.lib -Wl,/noimplib
  # the stub data DLL beside it; the real one replaces it below
  let dat = (glob $"data/in/icudt($major)l.dat" | first)
  let arch = ({x86_64: x64, aarch64: arm64} | get $c.platform.cpu)
  x ./out/genccode.exe -o -c $arch -e $"icudt($major)" -d out $dat
  rm $"out/icudt($major).dll" out/icudt.lib
  do $dll $"out/icudt($major)" out/icudt [$"out/icudt($major)l_dat.obj"] [-nostdlib '-Wl,/noentry']

  let o = $c.out
  mkdir $"($o)/bin" $"($o)/lib/pkgconfig" $"($o)/include/unicode"
  for l in [dt uc in io] { cp $"out/icu($l)($major).dll" $"($o)/bin/"; cp $"out/icu($l).lib" $"($o)/lib/" }
  for d in [common i18n io] { for h in (glob $"($d)/unicode/*.h") { cp $h $"($o)/include/unicode/" } }
  # what configure writes, for these library names
  let pc = {|name: string, desc: string, libs: string, requires: string|
    [
      $"prefix=($o | str replace -a '\' '/')" "libdir=${prefix}/lib" "includedir=${prefix}/include" ""
      $"Name: icu-($name)" $"Description: International Components for Unicode: ($desc)" $"Version: ($c.spec.version)"
      $"Requires.private: ($requires)" "Cflags: -I${includedir}" $"Libs: -L${libdir} ($libs)"
    ] | where { $in !~ ': $' } | str join "\n" | save -f $"($o)/lib/pkgconfig/icu-($name).pc"
  }
  do $pc uc "Common and Data libraries" "-licuuc -licudt" ""
  do $pc i18n "Internationalization library" "-licuin" "icu-uc"
  do $pc io "Stream and I/O Library" "-licuio" "icu-i18n"
}
