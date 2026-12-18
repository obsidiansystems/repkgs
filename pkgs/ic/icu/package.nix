{
  package,
  buildPkgs,
  platform,
  lib,
  on,
}:
let
  msvc = platform.abi == "msvc";
in
package (
  {
    name = "icu";
    patches = [ ./upstream-ssearch-snprintf-bound.patch ]; # a test trips _FORTIFY_SOURCE=3
  }
  // lib.on (!msvc) {
    uses = [ "autotools" ];
    autotools.root = "source";
    autotools.flags = [
      "--disable-icu-config"
    ]
    # icu.nu cross-buildroot makes that directory. /build is the sandbox's build dir on every Linux Nix
    ++ on platform.cross [ "--with-cross-build=/build/native-icu" ]
    # without it mh-darwin's install_name is a bare file name, which dyld looks up in the cwd
    ++ on (platform.os == "macos") [ "--enable-rpath" ];
    phases.before."autotools.configure" = on platform.cross [ "icu.cross-buildroot" ];
    phases.after."autotools.install" = [ "icu.relative-prefix" ];
    buildDependencies = on platform.cross [ buildPkgs.icu ];
    # its data tests run icutools with a Python that configure did not find on Windows
    tests.run = platform.os != "windows";
  }
  # configure does not know the msvc ABI, and the Visual Studio solution needs nmake for the
  # data: msvc.nu
  // lib.on msvc {
    phases = [ "msvc.build" ];
  }
)
