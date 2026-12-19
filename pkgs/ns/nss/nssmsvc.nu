use core.nu *

# (dependencies by their `dev` trees, where Windows keeps headers and import libraries)
# NSS on MSVC: its own gyp/ninja build, as build.sh --clang-cl runs it, without build.sh (which
# sets MSVC up through vswhere and the registry). gyp's ninja generator wants the build's
# environment in a file (custom environment files) instead of running vcvarsall; llvm_bindir
# is a directory with clang-cl, lld-link and llvm-lib (from $env, set by package.nix)
export def --env gyp []: nothing -> nothing {
  let c = (ctx)
  let nspr = ($c.deps | where name == nspr | get 0.dev | str replace -a '\' '/')
  let sqlite = ($c.deps | where name == sqlite | get 0.dev | str replace -a '\' '/')
  let zlib = ($c.deps | where name == zlib | get 0.dev | str replace -a '\' '/')
  let bin = $"($env.NIX_BUILD_TOP)/llvm-bin"
  mkdir $bin
  ^cp $env.CLANG_CL $"($bin)/clang-cl.exe"
  # clang-cl is jig, which reads its conf from etc/jig.json beside the bin dir it runs from
  mkdir $"($env.NIX_BUILD_TOP)/etc"
  ^cp $"($env.CLANG_CL | path dirname | path dirname)/etc/jig.json" $"($env.NIX_BUILD_TOP)/etc/jig.json"
  ^cp $env.LLD_LINK $"($bin)/lld-link.exe"
  ^cp $env.LLVM_LIB $"($bin)/llvm-lib.exe"
  # gyp's rules assemble with ml64.exe: LLVM's, under that name, on PATH below
  ^cp (which llvm-ml64 | get 0.path) $"($bin)/ml64.exe"
  cd $"($c.src)/nss"
  let params = ([
    --depth=. --generator-output=. -G ninja_use_custom_environment_files -G config=Release
    -Dclang_cl=1 -Dcc_is_clang=1 $"-Dllvm_bindir=($bin | str replace -a '\' '/')"
    -Dtarget_arch=x64 -Ddisable_tests=1 -Dsign_libs=0
    # the Python its gyp files run scripts with (python3 by default, not on PATH here)
    $"-Dpython=($env.NSS_PYTHON | str replace -a '\' '/')"
    -Denable_sslkeylogfile=1
    $"-Dnspr_include_dir=($nspr)/include/nspr" $"-Dnspr_lib_dir=($nspr)/lib"
    '-Dnss_dist_dir=<(DEPTH)/../dist'
    '-Dnss_dist_obj_dir=<(DEPTH)/../dist/Release'
    # softoken's database: the system sqlite, not NSS's bundled copy
    -Duse_system_sqlite=1 $"-Dsqlite_libs=($sqlite)/lib/sqlite3.lib"
    -Duse_system_zlib=1 $"-Dzlib_libs=($zlib)/lib/z.lib"
  ])
  # gyp looks for a Visual Studio installation unless given one; with custom environment files
  # it uses nothing from it
  $env.GYP_MSVS_VERSION = "2022"
  $env.GYP_MSVS_OVERRIDE_PATH = $env.NIX_BUILD_TOP
  # the gyp program as a module: on Windows the Python packages install no .exe launchers
  $env.PYTHONPATH = (glob $"($env.NSS_GYP | str replace -a '\' '/')/lib/python3*/site-packages" | str join ";")
  x $env.NSS_PYTHON -c "import sys, gyp; sys.exit(gyp.script_main())" -f ninja ...$params nss.gyp
  # the environment the generated commands run in, as vcvarsall would have set it up, with the
  # dependencies' headers on INCLUDE for clang-cl
  # and the SDK's tools (mt.exe, rc.exe) and ml64.exe on PATH
  let sdk = ($env.NSS_WINDOWS_SDK | str replace -a '\' '/')
  let v = (ls $"($sdk)/sdk/include" | get name | path basename | first)
  $env.PATH = ($env.PATH | prepend [$bin $"($sdk)/sdk/bin/($v)/x64"])
  # (the SDK's and runtime's headers too, for rc.exe, which has no sysroot of its own)
  $env.INCLUDE = ([$"($sdk)/crt/include"] ++ ([um shared ucrt winrt] | each { $"($sdk)/sdk/include/($v)/($in)" })
    ++ ($c.deps | each { $"($in.dev)/include" }) | where { path exists } | str join ";")
  let block = ($env | transpose k v | where {|e| ($e.v | describe) =~ '^(string|list)' }
    | each {|e| $"($e.k)=(if ($e.v | describe) =~ '^list' { $e.v | str join ';' } else { $e.v })" }
    | str join (char nul))
  $"($block)(char nul)" | save -f out/Release/environment.x64
}

export def build []: nothing -> nothing {
  let c = (ctx)
  x ninja -C $"($c.src)/nss/out/Release" $"-j($c.njobs)"
}

# dist/Release/{lib,bin} and dist/public/nss; the .pc as on Unix
export def install []: nothing -> nothing {
  let c = (ctx)
  let dist = $"($c.src)/dist"
  mkdir $"($c.out)/lib/pkgconfig" $"($c.out)/include" $"($c.out)/bin"
  ^cp -r $"($dist)/public/nss" $"($c.out)/include/nss"
  # gyp names import libraries <dll>.lib (nss3.dll.lib): <name>.lib, as -lnss3 and the .pc look
  # for them; static libraries (mozpkix) as they are
  for f in (ls $"($dist)/Release/lib" | where name =~ '\.(dll|lib)$' | get name) {
    let b = ($f | path basename)
    if ($b | str ends-with '.dll') { ^cp $f $"($c.out)/bin/" } else {
      ^cp $f $"($c.out)/lib/($b | str replace -r '\.dll\.lib$' '.lib')"
    }
  }
  for b in [certutil pk12util modutil] {
    if ($"($dist)/Release/bin/($b).exe" | path exists) { ^cp $"($dist)/Release/bin/($b).exe" $"($c.out)/bin/" }
  }
  pc
}

# the nss.pc distributions write, as nss.nu has it on Unix
def pc []: nothing -> nothing {
  let c = (ctx)
  let v = $c.spec.version
  $"prefix=${pcfiledir}/../..
libdir=${prefix}/lib
includedir=${prefix}/include/nss

Name: NSS
Description: Network Security Services
Version: ($v)
Requires: nspr >= 4.12
Libs: -L${libdir} -lssl3 -lsmime3 -lnss3 -lnssutil3
Cflags: -I${includedir}
" | save -f $"($c.out)/lib/pkgconfig/nss.pc"
}
