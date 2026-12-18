# The office suite, configured down to what the spreadsheet module needs: no Java, help,
# dictionaries, database drivers, GUI toolkits or update machinery. The libraries this set has are
# linked as packages; the rest are LibreOffice's own builds of its externals (external/*), from the
# tarballs in sources.toml
{
  package,
  pkgs,
  buildPkgs,
  sources,
  platform,
  lib,
  on,
  fetch,
  toolchain,
}:
let
  without = drop: builtins.filter (x: !builtins.elem x drop);
  windows = platform.os == "windows";
  # externals this set has as packages, used as such where LibreOffice links them from the system
  system = [
    "abw"
    "argon2"
    "boost"
    "bzip2"
    "cairo"
    "cdr"
    "clucene"
    "cppunit"
    "curl"
    "dragonbox"
    "ebook"
    "epubgen"
    "etonyek"
    "expat"
    "fast-float"
    "freehand"
    "frozen"
    "glm"
    "graphite"
    "harfbuzz"
    "hunspell"
    "hyphen"
    "icu"
    "icu-data"
    "langtagreg"
    "lcms2"
    "libexttextcat"
    "libjpeg-turbo"
    "liblangtag"
    "libnumbertext"
    "libpng"
    "libtiff"
    "libwebp"
    "libxml"
    "libxslt"
    "lzma"
    "md4c"
    "mdds"
    "mspub"
    "mwaw"
    "mythes"
    "odfgen"
    "openssl"
    "orcus"
    "pagemaker"
    "pixman"
    "python"
    "qxp"
    "raptor"
    "rasqal"
    "redland"
    "revenge"
    "sqlite3"
    "staroffice"
    "visio"
    "wpd"
    "wpg"
    "wps"
    "zlib"
    "zmf"
    "zstd"
    "zxcvbn-c"
    # cpython314's own
    "libffi"
  ]
  # xmlsec is LibreOffice's own on Linux, from this set on Windows (its MSCNG backend)
  ++ on windows [ "xmlsec" ];
  # the --with-system-<name> for an external, where it is not the external's own name. null: it
  # has none, another's switch covers it (icu, libxml, liblangtag, cairo, redland) or
  # --enable-python=system does
  switches = {
    icu-data = null;
    pixman = null;
    raptor = null;
    rasqal = null;
    langtagreg = null;
    libffi = null;
    libxslt = null;
    python = null;
    libjpeg-turbo = "jpeg";
    hyphen = "altlinuxhyph";
    zxcvbn-c = "zxcvbn";
    abw = "libabw";
    cdr = "libcdr";
    ebook = "libebook";
    epubgen = "libepubgen";
    etonyek = "libetonyek";
    freehand = "libfreehand";
    mspub = "libmspub";
    mwaw = "libmwaw";
    odfgen = "libodfgen";
    pagemaker = "libpagemaker";
    qxp = "libqxp";
    revenge = "librevenge";
    staroffice = "libstaroffice";
    visio = "libvisio";
    wpd = "libwpd";
    wpg = "libwpg";
    wps = "libwps";
    zmf = "libzmf";
  };
  systemSwitches = map (s: "--with-system-${s}") (
    builtins.filter (s: s != null) (map (e: switches.${e} or e) system)
  );
  externals = [
    "abw"
    "argon2"
    "boost"
    "box2d"
    "bzip2"
    "cairo"
    "cdr"
    "clucene"
    "cppunit"
    "curl"
    "dragonbox"
    "ebook"
    "epubgen"
    "etonyek"
    "expat"
    "fast-float"
    "freehand"
    "frozen"
    "glm"
    "graphite"
    "harfbuzz"
    "hunspell"
    "hyphen"
    "icu"
    "icu-data"
    "langtagreg"
    "lcms2"
    "libeot"
    "libexttextcat"
    "libffi"
    "libjpeg-turbo"
    "liblangtag"
    "libnumbertext"
    "libpng"
    "libtiff"
    "libwebp"
    "libxml"
    "libxslt"
    "lzma"
    "md4c"
    "mdds"
    "mspub"
    "mwaw"
    "mythes"
    "odfgen"
    "openssl"
    "orcus"
    "pagemaker"
    "pixman"
    "python"
    "qxp"
    "raptor"
    "rasqal"
    "redland"
    "revenge"
    "sqlite3"
    "staroffice"
    "visio"
    "wpd"
    "wpg"
    "wps"
    "xmlsec"
    "zlib"
    "zmf"
    "zstd"
    "zxcvbn-c"
  ]
  # Windows: no meson package here, so LibreOffice's own copy, run by cpython314; libepoxy,
  # Skia (which Windows draws with), IAccessible2's IDL and mDNSResponder, all of which a headless
  # Linux build leaves out
  ++ on windows [
    "epoxy"
    "IAccessible2"
    "mDNSResponder"
    "meson"
    "skia"
  ];
  # configure flags for every platform
  commonFlags = [
    # every external is in --with-external-tar already: nothing to download, so no wget or curl
    "--disable-fetch-external"
    "--disable-opensymbol"
    "--without-java"
    "--without-help"
    "--without-helppack-integration"
    "--without-myspell-dicts"
    "--without-fonts"
    "--without-doxygen"
    "--with-galleries=no"
    "--with-theme=colibre"
    "--disable-ccache"
    "--enable-odk" # the SDK: headers, IDL, unoidl-write and friends, in instdir/sdk
    "--disable-gpgmepp" # OpenPGP signing; NSS does X.509
    "--disable-dbus"
    "--disable-cups"
    "--disable-gstreamer-1-0"
    "--disable-online-update"
    "--disable-extension-update"
    "--disable-extension-integration"
    "--disable-sdremote"
    "--disable-report-builder"
    "--disable-lpsolve"
    "--disable-coinmp"
    "--disable-firebird-sdbc"
    "--disable-postgresql-sdbc"
    "--disable-mariadb-sdbc"
    "--disable-ldap"
    "--disable-pdfimport"
    "--disable-poppler"
    "--disable-libcmis"
    "--disable-dconf"
    "--disable-gio"
    "--disable-randr"
    "--disable-cve-tests"
    "--disable-zxing"
    "--disable-scripting-beanshell"
    "--disable-scripting-javascript"
    "--disable-ext-wiki-publisher"
    "--disable-librelogo"
    "--disable-epm"
    "--without-gssapi"
    "--without-krb5"
    "--without-system-libs"
    "--without-system-headers"
  ];
  # Windows: the MSVC runtime and SDK with ATL and the SDK's tools (midl, rc, mt), which the
  # toolchain's own sysroot leaves out
  windowsSdk = fetch.windowsSdk {
    manifest = pkgs.windows-sdk.sources.fetch "default";
    arch = platform.cpu;
    extras = [
      "atl"
      "tools"
    ];
  };
  # busybox applets LibreOffice's configure and gbuild look for by name, which the seed has no
  # file for: copies of busybox under those names
  windowsApplets = [
    "unzip"
    "gunzip"
    "xzcat"
    "bunzip2"
    "md5sum"
    "sha256sum"
  ];
  windowsFlags = [
    # config.guess knows no busybox-w32; LibreOffice's Windows code paths key on cygwin
    "--build=x86_64-pc-cygwin"
    "--disable-cli" # C# UNO bindings: csc.exe
    "--enable-python=system"
    # system NSS is the default on Linux only
    "--with-system-nss"
    # embedded OpenType fonts: libeot's gbuild project fails to start under busybox-w32
    "--disable-eot"
    # as on Linux: the AX_BOOST_* checks find no library unless named
    "--with-boost-date-time=boost_date_time"
    "--with-boost-filesystem=boost_filesystem"
    "--with-boost-iostreams=boost_iostreams"
    "--with-boost-locale=boost_locale"
  ]
  ++ systemSwitches;

  # on Windows: configure and gbuild under the seed's busybox-w32 sh, clang-cl the compiler
  # (lld-link, llvm-ml64, llvm-readobj for what Visual Studio's link, ml64 and dumpbin do), the
  # runtime and SDK from windowsSdk, cpython314 the Python. Paths with forward slashes throughout,
  # as busybox-w32 and gbuild take them
  windowsPhases = [
    "libreoffice.tarballs"
    {
      name = "build";
      run = ''
        let top = ($env.NIX_BUILD_TOP | str replace -a '\' '/')
        let sdk = ('${windowsSdk}' | str replace -a '\' '/')
        let py = ('${pkgs.cpython314}' | str replace -a '\' '/')
        let v = (ls $"($sdk)/sdk/include" | get name | path basename | first)
        let arch = ({x86_64: x64, aarch64: arm64} | get $c.platform.cpu)
        let tools = $"($top)/tools"
        mkdir $tools
        let msvcTools = (['${pkgs.clang-cl}/bin' '${pkgs.winflexbison}/bin'] | str replace -a '\' '/')
        $env.PATH = ($env.PATH | prepend ([$tools $"($sdk)/sdk/bin/($v)/($arch)" $py] ++ $msvcTools))
        # cygpath for busybox-w32 paths, as a program: make's $(shell) runs it without a shell
        x clang-cl /nologo /O2 /MD '${./windows/cygpath.c}' $"/Fe:($tools)/cygpath.exe"
        # -l<name> and -L<dir> in the cl driver's and lld-link's spelling, wherever configure and
        # gbuild leave them: clang-cl and lld-link as wrappers, the tools dir being first on PATH
        let clangCl = $"($msvcTools.0)/clang-cl.exe"
        # the toolchain's own, not clang-cl's with library dirs first: `lld-link -lib` wants -lib first
        let lldLink = (which llvm-readobj | get 0.path | path dirname | path join lld-link.exe | str replace -a '\' '/')
        x $clangCl /nologo /O2 $"-DTOOL=\"($clangCl)\"" -DCL_DRIVER=1 '${./windows/msvc-args.c}' $"/Fe:($tools)/clang-cl.exe"
        x $clangCl /nologo /O2 $"-DTOOL=\"($lldLink)\"" -DCL_DRIVER=0 '${./windows/msvc-args.c}' $"/Fe:($tools)/lld-link.exe"
        let busybox = (which busybox | get 0.path)
        for n in ('${builtins.toJSON windowsApplets}' | from json) { cp $busybox $"($tools)/($n).exe" }
        # the dependencies' headers and import libraries, as a Visual Studio environment would
        # give them: the cl driver reads options from CL, lld-link from LINK (INCLUDE and LIB are
        # names gbuild uses for its own make variables)
        let roots = ($c.deps | each {|d| [($d.dev? | default "") $d.root] } | flatten | where { $in != "" } | uniq | str replace -a '\' '/')
        # and their programs (xsltproc) and DLLs, ahead of the build tools': what gbuild builds and runs
        # here (gencoll_rule, saxparser) finds them on PATH, and a windows-gnu tool of the same
        # library (icu's genbrk) has its own DLLs beside it
        $env.PATH = ($env.PATH | prepend ($roots | each { $"($in)/bin" } | where { path exists }))
        # the builder's %INCLUDE% (for llvm-rc) would land in gbuild's $(INCLUDE), in the midl rules
        hide-env -i INCLUDE
        # boost: no auto-linking by #pragma to Boost's versioned library names, which its system
        # layout does not have; and its DLLs
        $env.CL = ($roots | each { $"($in)/include" } | where { path exists } | each { $"/imsvc($in)" } | append [/DBOOST_ALL_NO_LIB /DBOOST_ALL_DYN_LINK] | str join " ")
        # cpython314 keeps its import libraries in libs/; Python.h names them itself
        $env.LINK = ($roots | each { $"($in)/lib" } | append $"($py)/libs" | where { path exists } | each { $"/libpath:($in)" } | str join " ")
        # pkg-config in the cl driver's and lld-link's spelling (/I, /libpath:, <name>.lib)
        let pkgconf = (which pkgconf | get 0.path | str replace -a '\' '/')
        x clang-cl /nologo /O2 $"-DTOOL=\"($pkgconf)\"" '-DARGS="--msvc-syntax"' '${toolchain.shim}' $"/Fe:($tools)/pkg-config.exe"
        $env.PKG_CONFIG = $"($tools)/pkg-config.exe"
        $env.PKG_CONFIG_PATH = ($roots | each {|r| [$"($r)/lib/pkgconfig" $"($r)/share/pkgconfig"] } | flatten | where { path exists } | str join ";")
        # CLucene's CMake writes its .pc files on Unix only: what libclucene-core.pc would say
        let clucene = ($c.deps | where name == clucene | get 0.dev | str replace -a '\' '/')
        $env.CLUCENE_CFLAGS = $"-I($clucene)/include"
        $env.CLUCENE_LIBS = $"-L($clucene)/lib -lclucene-core -lclucene-shared"
        note pkg-config-path $env.PKG_CONFIG_PATH
        $env.CC = "clang-cl.exe"
        $env.CXX = "clang-cl.exe"
        $env.ML_EXE = (which llvm-ml64 | get 0.path | str replace -a '\' '/')
        $env.LINK_EXE = $"($tools)/lld-link.exe"
        $env.DUMPBIN_EXPORTS = $"(which llvm-readobj | get 0.path | str replace -a '\' '/') --coff-exports"
        $env.MAKE = (which make | get 0.path | str replace -a '\' '/')
        $env.PYTHON = $"($py)/python.exe"
        $env.PYTHON_CFLAGS = $"-I($py)/include"
        $env.PYTHON_LIBS = $"($py)/libs/python314.lib"
        # the Makefile refuses to build as root, and `id -u` is 0 under busybox-w32
        $env.container = "busybox-w32"
        # a failing check is in config.log, which the build directory does not outlive
        try {
          (x sh ./configure ...('${builtins.toJSON (commonFlags ++ windowsFlags)}' | from json)
          $"--with-external-tar=($top)/tarballs" $"--with-msvc-tools=($sdk)/crt"
          $"--with-windows-sdk-dir=($sdk)/sdk" $"--with-windows-sdk-version=($v)")
        } catch {|e|
          let log = (open --raw config.log | lines)
          let end = ($log | enumerate | where item =~ '^## Cache variables' | get -o 0.index | default ($log | length))
          # the last check, without the program it tried
          let start = ($log | first $end | enumerate | where item =~ '^configure:\d+: checking' | get -o index | default [0] | last)
          $log | first $end | skip $start | where { $in !~ '^\| ' } | str join "\n" | print -e $in
          error make {msg: $"configure: ($e.msg)"}
        }
        # -k: every failure of a run in the log, while the Windows build is being brought up
        x make -k $"-j($c.njobs)" build
      '';
    }
    "libreoffice.install"
  ];

in
package {
  name = "libreoffice";
  # on Windows gbuild runs under busybox-w32 with clang-cl (windowsPhases): no autotools build
  # system, whose configure and libtool do not know the MSVC ABI
  uses = on (!windows) [ "autotools" ];
  patches = [
    ./no-opensymbol.patch
    # headers newer libc++ no longer pulls in transitively
    ./missing-includes.patch
  ]
  ++ on windows [
    # a given toolchain instead of a Visual Studio installation, a POSIX shell instead of Cygwin
    ./windows-given-toolchain.patch
    # cl.exe extends a class's dllexport to its nested classes, clang-cl does not: export
    # ScSubTotalParam::SubtotalGroup itself, whose members scui uses across the DLL boundary
    ./windows-nested-dllexport.patch
  ];
  autotools = on (!windows) {
    # gbuild builds in the source tree, workdir/ and instdir/ beside it
    outOfTree = false;
    flags = [
      "--with-external-tar=/build/tarballs"
    ]
    ++ commonFlags
    # LibreOffice's Linux build always takes fontconfig from the system. No GUI toolkit there yet:
    # the headless office (conversions, scripting)
    ++ on (!windows) (
      [
        "--disable-gui"
        # not on Windows, where LibreOffice draws with Skia
        "--disable-skia"
        "--with-system-fontconfig"
        "--enable-python=system"
        # the AX_BOOST_* checks look for the libraries in a -L of BOOST_LDFLAGS, empty when boost is
        # on the default search path: name them instead
        "--with-boost-date-time=boost_date_time"
        "--with-boost-filesystem=boost_filesystem"
        "--with-boost-iostreams=boost_iostreams"
        "--with-boost-locale=boost_locale"
      ]
      ++ systemSwitches
    );
    buildTarget = [ "build" ]; # gbuild; `make check` is separate
  };
  env.LO_EXTERNALS = builtins.toJSON (map sources.fetch (without system externals));
  phases =
    if windows then
      windowsPhases
    else
      {
        before."autotools.configure" = [ "libreoffice.tarballs" ];
        replace."autotools.install" = [
          "libreoffice.install"
          "libreoffice.pythonhome"
        ];
        # --enable-python=system asks distutils for the headers and library, which Python 3.12
        # dropped; it takes them from the environment instead
        replace."autotools.configure" = [
          {
            name = "configure";
            run = ''
              $env.PYTHON_CFLAGS = (^pkg-config --cflags python3-embed | str trim)
              $env.PYTHON_LIBS = (^pkg-config --libs python3-embed | str trim)
              # it runs `$PYTHON meson`, which wants the script: ours is .meson behind its launcher
              $env.MESON = (which meson | get 0.path | path dirname | path join .meson)
              # external/xmlsec's autoreconf wants pkg.m4, and ACLOCAL_PATH has only dependencies'
              # macros; the build that follows runs in this environment
              # externals' boost.m4 (liborcus) tries the compiler's default path only after `cd ""`
              # fails under sh, so it never finds the headers unless told where boost is
              $env.BOOST_ROOT = ($c.deps | where name == boost | get 0.root)
              $env.ACLOCAL_PATH = ([$env.ACLOCAL_PATH? (tool pkgconf | path dirname -n 2 | path join share aclocal)] | compact -e | str join ":")
              autotools configure
            '';
          }
        ];
      };
  tests.run = false; # make check is hours of unit tests
  # gbuild's C objects (oosplash, pyuno's wrapper, clew) come out without DWARF
  debug = false;
  # LibreOffice on Windows uses neither fontconfig nor FreeType
  dependencies =
    builtins.filter
      (
        p:
        !(
          windows
          && builtins.elem p.pname [
            "fontconfig"
            "freetype"
          ]
        )
      )
      [
        pkgs.argon2
        pkgs.boost
        pkgs.bzip2
        pkgs.clucene
        pkgs.cairo
        pkgs.cppunit
        pkgs.cpython314
        pkgs.curl
        pkgs.dragonbox
        pkgs.expat
        pkgs.fast-float
        pkgs.fontconfig
        pkgs.freetype
        pkgs.frozen
        pkgs.glm
        pkgs.graphite2
        pkgs.harfbuzz
        pkgs.hunspell
        pkgs.hyphen
        pkgs.icu
        pkgs.lcms2
        pkgs.libabw
        pkgs.libcdr
        pkgs.libe-book
        pkgs.libepubgen
        pkgs.libetonyek
        pkgs.libexttextcat
        pkgs.libfreehand
        pkgs.libjpeg-turbo
        pkgs.liblangtag
        pkgs.libmspub
        pkgs.libmwaw
        pkgs.libnumbertext
        pkgs.libodfgen
        pkgs.liborcus
        pkgs.libpagemaker
        pkgs.libpng
        pkgs.libqxp
        pkgs.librevenge
        pkgs.libstaroffice
        pkgs.libtiff
        pkgs.libvisio
        pkgs.libwebp
        pkgs.libwpd
        pkgs.libwpg
        pkgs.libwps
        pkgs.libxml2
        pkgs.libxslt
        pkgs.libzmf
        pkgs.md4c
        pkgs.mdds
        pkgs.mythes
        pkgs.nss
        pkgs.openssl
        pkgs.redland
        pkgs.sqlite
        pkgs.xz
        pkgs.zlib
        pkgs.zstd
        pkgs.zxcvbn-c
      ]
    ++ on windows [ pkgs.xmlsec ];
  buildDependencies = [
    buildPkgs.perl
    buildPkgs.gperf
    buildPkgs.bison
    buildPkgs.zip
    buildPkgs.pkgconf
  ]
  # Windows: flex is winflexbison's and Python cpython314 for the MSVC ABI, both run from their
  # store paths (windowsPhases); GNU patch, as busybox's lacks options gbuild uses
  ++ on windows [
    buildPkgs.patch
    buildPkgs.icu # genbrk, genccode, gencmn: the msvc icu has its libraries only
  ]
  ++ on (!windows) [
    buildPkgs.flex
    buildPkgs.unzip
    buildPkgs.meson
    buildPkgs.ninja
    buildPkgs.nasm
    buildPkgs.cpython314
    buildPkgs.libxslt # xsltproc
    buildPkgs.libxml2 # xmllint
    buildPkgs.icu # genbrk, genccode, gencmn for the system icu
    # external/xmlsec regenerates its configure
    buildPkgs.autoconf
    buildPkgs.automake
    buildPkgs.libtool
  ];
}
