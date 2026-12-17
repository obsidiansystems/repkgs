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
    "boost"
    "bzip2"
    "curl"
    "expat"
    "icu"
    "icu-data"
    "libjpeg-turbo"
    "libpng"
    "libtiff"
    "libwebp"
    "libxml"
    "libxslt"
    "lzma"
    "openssl"
    "python"
    "sqlite3"
    "zlib"
    "zstd"
    # cpython314's own
    "libffi"
  ];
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
  patches = [ ./no-opensymbol.patch ];
  autotools = {
    # gbuild builds in the source tree, workdir/ and instdir/ beside it
    outOfTree = false;
    flags = [
      "--with-external-tar=/build/tarballs"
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
      "--disable-odk"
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
      "--disable-database-connectivity"
      "--disable-cve-tests"
      "--disable-zxing"
      "--disable-scripting-beanshell"
      "--disable-scripting-javascript"
      "--disable-ext-wiki-publisher"
      "--disable-librelogo"
      "--disable-epm"
      "--disable-nss"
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
      ]
      ++ map (e: "--with-system-${e}") (
        without [
          "icu-data"
          "libffi"
          "libjpeg-turbo"
          "python"
          "libxslt"
        ] system
      )
      ++ [ "--with-system-jpeg" ]
    );
    buildTarget = [ "build-nocheck" ];
  };
  env.LO_EXTERNALS = builtins.toJSON (map sources.fetch (without system externals));
  phases.before."autotools.configure" = [ "libreoffice.tarballs" ];
  phases.replace."autotools.install" = [ "libreoffice.install" ];
  tests.run = false; # make check is hours of unit tests
  dependencies = lib.on (!windows) [
    pkgs.boost
    pkgs.bzip2
    pkgs.cpython314
    pkgs.curl
    pkgs.expat
    pkgs.fontconfig
    pkgs.freetype
    pkgs.icu
    pkgs.libjpeg-turbo
    pkgs.libpng
    pkgs.libtiff
    pkgs.libwebp
    pkgs.libxml2
    pkgs.libxslt
    pkgs.openssl
    pkgs.sqlite
    pkgs.xz
    pkgs.zlib
    pkgs.zstd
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
  ];
}
