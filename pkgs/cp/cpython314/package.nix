# CPython itself, the interpreter package. The python *build system* module is what builds wheels.
{
  package,
  sources,
  pkgs,
  platform,
  buildPkgs,
  on,
  lib,
  pythonProject,
}:
let
  msvc = platform.abi == "msvc";
  # a Windows build machine runs its msvc builds: PCbuild's own _freeze_module.exe freezes there
  nativeFreeze = msvc && platform.buildName == "${platform.cpu}-windows-gnu";
  self = package args // pythonProject package self;
  args = {
    name = "cpython314";
    # include/ and libs/ are what extension builds find through sysconfig, relative to python.exe
    dev = false;
    # configure: "cross build not supported" for mingw
    platforms.libc = [
      "glibc"
      "musl"
      "apple"
      "msvc"
    ];
    uses = [ (if msvc then "vcxproj" else "autotools") ];
    autotools = lib.on (!msvc) {
      flags = [
        "--disable-test-modules"
        "--without-ensurepip"
        "--with-openssl=${pkgs.openssl}"
        "--with-system-libmpdec"
        "ac_cv_file__dev_ptmx=yes"
        "ac_cv_file__dev_ptc=no"
        # by name: AC_PATH_TOOL would record the toolchain's store path in _sysconfigdata
        "ac_cv_path_LLVM_PROFDATA=llvm-profdata"
        "ac_cv_path_ac_pt_LLVM_PROFDATA=llvm-profdata"
        "ac_cv_path_LLVM_AR=llvm-ar"
        "ac_cv_path_ac_pt_LLVM_AR=llvm-ar"
      ]
      # cross: configure needs a same-version build-machine python and cannot run test programs
      ++ on platform.cross [
        "--with-build-python=python3" # by name: _sysconfigdata records CONFIG_ARGS
        "ac_cv_buggy_getaddrinfo=no"
      ];
    };
    # no compiled-in PREFIX: an installed python is where its binary (/proc/self/exe, as macOS
    # asks the OS) or libpython is, a build tree one uses the source dir. sysconfig data and .pyc
    # paths relative, python-config from $0. LIBPL gets no copy of the build Makefile and
    # python-config.py (records of the build, nothing reads them)
    patches = [
      ./relocatable.patch
      ./upstream-darwin-cross-xopen.patch
    ];
    # pcbuild.proj is the solution's traversal project. _freeze_module is a build-machine tool
    # (cpython.frozen-modules stands in), the py launcher and shell extension are installer material
    vcxproj = lib.on msvc {
      projects = [ "PCbuild/pcbuild.proj" ];
      exclude = [
        "_freeze_module"
        "pylauncher"
        "pywlauncher"
        "pyshellext"
      ];
      # PCbuild compiles these libraries in from source directories it is pointed at
      properties = {
        bz2Dir = "${pkgs.bzip2.src}/";
        mpdecimalDir = "${pkgs.mpdecimal.src}/";
        lzmaDir = "${sources.fetch "xz"}/";
        sqlite3Dir = "${sources.fetch "sqlite"}/";
        zstdDir = "${pkgs.zstd.src}/";
        zlibNgDir = "${sources.fetch "zlib-ng"}/";
        # _ctypes, against ours rather than PCbuild's prebuilt externals
        libffiIncludeDir = "${pkgs.libffi.dev}/include";
        libffiOutDir = "${pkgs.libffi.dev}/lib/";
      };
      install.DynamicLibrary = "DLLs";
      install.Application = ".";
    };
    phases.before."vcxproj.configure" = lib.on msvc [
      "cpython.properties"
      "cpython.frozen-modules"
      "cpython.zlib-ng-headers"
    ];
    phases.after."vcxproj.install" = lib.on msvc [ "cpython.windows-layout" ];
    phases.after."autotools.install" = lib.on (!msvc) [ "cpython.build-details" ];
    tests.run = false; # hours
    # msvc: PCbuild compiles the others in from their sources (vcxproj.properties), _ctypes links
    # libffi-8.dll
    dependencies =
      if msvc then
        [ pkgs.libffi ]
      else
        [
          pkgs.zlib
          pkgs.xz
          pkgs.bzip2
          pkgs.libffi
          pkgs.openssl
          pkgs.expat
          pkgs.sqlite
          pkgs.mpdecimal
        ];
    buildDependencies = on (platform.cross && !nativeFreeze) [ buildPkgs.cpython ];
    bin = [ (if msvc then "python" else "python3") ];
    # bin/ is where finish.nu looks; the Windows layout has python.exe at the root
    # bin/python3 for what runs it by that name (the python build system)
    links = lib.on msvc {
      "bin/python" = "../python";
      "bin/python3" = "../python";
    };
  };
in
self
