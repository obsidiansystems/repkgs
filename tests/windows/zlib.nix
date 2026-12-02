# zlib built natively on a windows build machine with the bootstrap's mingw-w64 `cc` and the seed's
# GNU make, through zlib's own win32/Makefile.gcc, then its example.exe self-test and a minigzip
# round trip. The package set does not run on windows yet (cmake, the GNU userland), so this goes
# around it, as fetch.nix does.
#   nix-build tests/windows/zlib.nix --argstr seed <store path base name of an unpacked windows seed>
{
  system ? "x86_64-windows",
  seed ? null,
}:
let
  bootstrap = import ../../bootstrap {
    inherit system;
    seed = if seed == null then null else { outPath = builtins.storePathBaseName seed; };
  };
  toolchain = bootstrap.toolchain."x86_64-windows-gnu" { };
in
derivation {
  name = "zlib-windows-test";
  inherit system;
  builder = "${bootstrap.seed}/bin/nu";
  src = bootstrap.source "zlib";
  PATH = "${toolchain.cc}/bin;${bootstrap.seed}/bin";
  __contentAddressed = true;
  outputHashMode = "recursive";
  outputHashAlgo = "sha256";
  args = [
    "--no-config-file"
    "-c"
    ''
      cp -r $env.src build
      ^chmod -R u+w build
      cd build
      let sh = (which sh | first | get path | str replace -a '\' '/')
      ^make -f win32/Makefile.gcc $"SHELL=($sh)" CC=cc AR=llvm-ar libz.a example.exe minigzip.exe
      ^./example.exe
      let back = ("hello from zlib on windows" | ^./minigzip.exe | ^./minigzip.exe -d)
      print $back
      if $back != "hello from zlib on windows" { error make {msg: "minigzip round trip failed"} }
      mkdir $"($env.out)/lib" $"($env.out)/include" $"($env.out)/bin"
      cp libz.a $"($env.out)/lib/"
      cp zlib.h zconf.h $"($env.out)/include/"
      cp example.exe minigzip.exe $"($env.out)/bin/"
    ''
  ];
}
