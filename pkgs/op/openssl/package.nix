{
  package,
  buildPkgs,
  platform,
  on,
}:
let
  msvc = platform.abi == "msvc";
  # a Windows build machine, also for the msvc ABI, which counts as cross from its windows-gnu
  windowsNative = platform.os == "windows" && builtins.match ".*-windows-.*" platform.buildName != null;
in
package {
  name = "openssl";
  # engines and providers next to the loaded libcrypto (reloc.h) instead of a configured libdir
  patches = [
    ./relocatable.patch
  ]
  ++ on msvc [
    ./msvc-abi-reloc-from-bin.patch
    ./msvc-abi-import-lib-names.patch
  ];
  cc.cflags = [ "-DOSSL_RELOCATABLE" ];
  uses = [ "make" ];
  # --openssldir is the ambient path, not a store path
  make.configureScript = "Configure";
  # msvc: OpenSSL's VC-* targets want cl, link and nmake, msvc-clang.conf is mingw64's build over
  # the MSVC ABI (x86_64 only, as mingw64)
  make.configureFlags =
    (
      if msvc then
        [
          "--config=${./msvc-clang.conf}"
          "mingw64-msvc-abi"
          # cc.cflags reach the compiler through jig, which the msvc cc goes without
          "-DOSSL_RELOCATABLE"
        ]
      else
        [ platform.opensslTarget ]
    )
    ++ [
      "--libdir=lib"
      "--openssldir=/etc/ssl"
      "shared"
      "no-tests"
    ]
  ++ on (platform.os == "linux") [ "enable-ktls" ];
  # Windows runs no script by its #! line. Every perl of the build loads UnixPaths, and the
  # Makefile names perl by PATH: $^X has backslashes, which sh drops
  env = on windowsNative {
    PERL = "perl";
    PERL5LIB = "${./unix-paths}";
    PERL5OPT = "-MUnixPaths";
  };
  phases.replace = on windowsNative {
    "make.configure" = {
      name = "configure";
      run = ''x perl Configure $"--prefix=($c.out)" ...(options make).configureFlags'';
    };
  };
  make.installTarget = [
    "install_sw"
    "install_ssldirs"
    "install_man_docs" # not install_docs: the HTML copy of the same pages
  ];
  make.installFlags = [ "OPENSSLDIR=$(prefix)/etc/ssl" ];
  # c_rehash is a perl script: perl would become a runtime dependency
  phases.after."make.install" = [
    {
      name = "no-c_rehash";
      run = "rm ($c.out)/bin/c_rehash";
    }
  ]
  # the .pc files say -lcrypto, which clang over the MSVC ABI looks up as crypto.lib. No static
  # libcrypto.a beside libcrypto.lib: CMake's FindOpenSSL would take it first for clang
  ++ on msvc [
    {
      name = "msvc-libs";
      run = ''
        rm $"($c.out)/lib/libcrypto.a" $"($c.out)/lib/libssl.a"
        for f in (glob $"($c.out)/lib/pkgconfig/*.pc") {
          open --raw $f | str replace -a -r '-l(crypto|ssl)\b' '-llib$1' | save -f $f
        }
      '';
    }
  ];
  tests.run = false;
  buildDependencies = [ buildPkgs.perl ] ++ on msvc [ buildPkgs.nasm ];
  tests.version = "version";
}
