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
}:
let
  without = drop: builtins.filter (x: !builtins.elem x drop);
  windows = platform.os == "windows";
  # externals this set has as packages, used as such where LibreOffice links them from the system
  system = lib.on (!windows) [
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
  ];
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
  ];
in
package {
  name = "libreoffice";
  uses = [ "autotools" ];
  patches = [
    ./no-opensymbol.patch
    # headers newer libc++ no longer pulls in transitively
    ./missing-includes.patch
  ];
  autotools = {
    # gbuild builds in the source tree, workdir/ and instdir/ beside it
    outOfTree = false;
    flags = [
      "--with-external-tar=/build/tarballs"
      # every external is in that directory already: nothing to download, so no wget or curl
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
      "--disable-skia"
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
    ]
    # LibreOffice's Linux build always takes fontconfig from the system. No GUI toolkit there yet:
    # the headless office (conversions, scripting)
    ++ on (!windows) (
      [
        "--disable-gui"
        "--with-system-fontconfig"
        "--enable-python=system"
        # the AX_BOOST_* checks look for the libraries in a -L of BOOST_LDFLAGS, empty when boost is
        # on the default search path: name them instead
        "--with-boost-date-time=boost_date_time"
        "--with-boost-filesystem=boost_filesystem"
        "--with-boost-iostreams=boost_iostreams"
        "--with-boost-locale=boost_locale"
      ]
      ++ map (s: "--with-system-${s}") (
        builtins.filter (s: s != null) (map (e: switches.${e} or e) system)
      )
    );
    buildTarget = [ "build" ]; # gbuild; `make check` is separate
  };
  env.LO_EXTERNALS = builtins.toJSON (map sources.fetch (without system externals));
  phases.before."autotools.configure" = [ "libreoffice.tarballs" ];
  # make has come back 0 with the build unfinished, at a different point each time and without an
  # error (cause unknown). Another `make build` carries on from there; the office binary is the
  # proof it got to the end
  phases.after."autotools.build" = {
    name = "built";
    run = ''
      for attempt in 1..3 {
        if ("instdir/program/soffice.bin" | path exists) { break }
        print -e $"make build came back before the end; again, attempt ($attempt)"
        ^make $"-j($c.njobs)" build
      }
      if not ("instdir/program/soffice.bin" | path exists) { error make {msg: "make build stopped before instdir/program/soffice.bin"} }
    '';
  };
  phases.replace."autotools.install" = [ "libreoffice.install" ];
  # --enable-python=system asks distutils for the headers and library, which Python 3.12 dropped;
  # it takes them from the environment instead
  phases.replace."autotools.configure" = if windows then [ "autotools.configure" ] else [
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
  tests.run = false; # make check is hours of unit tests
  # gbuild's C objects (oosplash, pyuno's wrapper, clew) come out without DWARF
  debug = false;
  dependencies = lib.on (!windows) [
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
  ];
  buildDependencies = [
    buildPkgs.perl
    buildPkgs.gperf
    buildPkgs.bison
    buildPkgs.flex
    buildPkgs.zip
    buildPkgs.unzip
    buildPkgs.pkgconf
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
