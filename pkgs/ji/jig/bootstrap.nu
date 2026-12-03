# jig (src/*.cc + BLAKE3), built once for the build machine against the musl sysroot, static-pie.
# Installed here conf-less as bin/clang and bin/clang++: the compile cache in front of the seed
# clang for the rest of the bootstrap. cc.nu copies the same binary next to a per-platform conf.
# The unit tests run first. A failing assert fails the derivation.
use ../../../bootstrap/lib.nu *

def main []: nothing -> nothing {
  let out = $env.out
  let b3 = $"($env.blake3)/c"
  let zstd = $"($env.zstd)/lib"
  let jsn = $"($env.NIX_BUILD_TOP)/json"
  mkdir $jsn $"($out)/bin"
  cp $env.json_hpp $"($jsn)/json.hpp"
  cd $env.NIX_BUILD_TOP

  let win = ($env.os == "windows")
  # BLAKE3's assembly comes per ABI: the mingw-w64 one on windows
  let asm = (if $win { "windows_gnu" } else { "unix" })

  # BLAKE3: portable C plus the hand-written SIMD for this cpu (x86-64: .S files, aarch64: NEON intrinsics)
  let simd = (match $env.cpu {
    "x86_64" => { {srcs: (files $"($b3)/blake3_{sse2,sse41,avx2,avx512}_x86-64_($asm).S"), defs: []} }
    "aarch64" => { {srcs: [$"($b3)/blake3_neon.c"], defs: [-DBLAKE3_USE_NEON=1]} }
    _ => { {srcs: [], defs: [-DBLAKE3_NO_SSE2 -DBLAKE3_NO_SSE41 -DBLAKE3_NO_AVX2 -DBLAKE3_NO_AVX512 -DBLAKE3_USE_NEON=0]} }
  })
  let b3objs = (compile ((ccflags) ++ [-O3 -fPIC $"-I($b3)"] ++ $simd.defs) (
    [blake3.c blake3_dispatch.c blake3_portable.c] | each { $"($b3)/($in)" } | append $simd.srcs
    | each {|f| {src: $f, obj: $"obj/($f | path basename).o"} }))
  # libzstd from source: single-threaded, no legacy formats, no asm (huf_decompress_amd64.S wants
  # CET notes we do not emit), no dictBuilder/deprecated
  let zobjs = (compile ((ccflags) ++ [-O2 -fPIC -DZSTD_DISABLE_ASM -DZSTD_LEGACY_SUPPORT=0 -DXXH_NAMESPACE=ZSTD_]) (
    files $"($zstd)/{common,compress,decompress}/*.c" | each {|f| {src: $f, obj: $"obj/zstd/($f | path basename).o"} }))

  let cxxflags = (ccflags | where { $in != "-unwindlib=none" }) ++ [
    -x c++ -std=c++26 -stdlib=libc++ -O2 -Wall -Wextra -Werror -Wno-unused-command-line-argument
    # every [] / front() / subspan / optional deref is bounds-checked and traps (no exceptions needed)
    -D_LIBCPP_HARDENING_MODE=_LIBCPP_HARDENING_MODE_EXTENSIVE -fno-exceptions
    # every integer overflow / truncation / bad shift / OOB array index in our code traps too
    # (BLAKE3 objects are compiled separately without: hashing wraps by design)
    "-fsanitize=signed-integer-overflow,unsigned-integer-overflow,shift,integer-divide-by-zero,implicit-integer-truncation,implicit-integer-sign-change,bounds,pointer-overflow"
    -fsanitize-trap=all -fno-sanitize-recover=all
    $"-DJIG_STORE_DIR=\"($env.storeDir | str replace -a '\' '\\')\"" "-isystem" $b3 "-isystem" $jsn "-isystem" $zstd $"-I($env.jig)"]
  let objs = (compile $cxxflags (files $"($env.jig)/*.cc" | each {|f| {src: $f, obj: $"obj/($f | path parse | get stem).o"} }))
  let common = ($objs | where { ($in | path basename) not-in [main.o jig_test.o] }) ++ $b3objs ++ $zobjs
  # windows has no static-pie: a plain static .exe, which is relocatable anyway; Winsock from ws2_32
  let exe = (if $win { ".exe" } else { "" })
  # windows: through PATH, which finds clang++.exe; an explicit path would want the .exe spelled out
  let link = [(if $win { "clang++" } else { $"($env.llvm)/bin/clang++" }) ...(ccflags | where { $in != "-unwindlib=none" }) -unwindlib=libunwind -stdlib=libc++ (if $win { "-static" } else { "-static-pie" })]
  let libs = (if $win { [-lws2_32] } else { [] })
  # jig_test makes POSIX trees (/tmp, symlinks, modes): not on windows yet
  if not $win {
    x ...$link -o jig_test obj/jig_test.o ...$common ...$libs
    print -e (x ./jig_test)
  }
  x ...$link -o $"($out)/bin/jig($exe)" obj/main.o ...$common ...$libs
  x llvm-strip $"($out)/bin/jig($exe)"
  # symlinks keep /proc/self/exe = jig (no etc/ conf here -> JIG_CC mode) "++" in the name selects C++.
  # Windows: copies, as a symlink there needs a privilege and clang.exe on PATH is a symlink nothing resolves
  for n in [clang clang++] {
    if $win { cp $"($out)/bin/jig.exe" $"($out)/bin/($n).exe" } else { x ln -s jig $"($out)/bin/($n)" }
  }
  note jig $"(ls $"($out)/bin" | length) entries in bin/"
}
