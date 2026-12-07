# The seed: every build-machine binary needed before the set can build its own userland, static
# musl, built once with nixpkgs (later: by the package set itself). `system` is where the seed
# runs, `buildSystem` where it is built: static musl is a cross build to nixpkgs either way.
#   ./upload.nu builds -A nar per system, uploads to the GitHub release and rewrites ./sources.toml
{
  nixpkgs ? import ../../../nix/nixpkgs.nix,
  system ? builtins.currentSystem,
  buildSystem ? builtins.currentSystem,
}:
let
  cross = system != buildSystem;
  cpu = builtins.head (builtins.split "-" system);
  # a windows build machine has no unix userland to bootstrap: its seed is static mingw-w64, and
  # only what fetching and unpacking sources needs, for now (seedWindows below)
  windows = builtins.elemAt (builtins.split "-" system) 2 == "windows";
  ps = import nixpkgs {
    localSystem = buildSystem;
    crossSystem = {
      config = if windows then "${cpu}-w64-mingw32" else "${cpu}-unknown-linux-musl";
      isStatic = true;
    };
  };
  pkgs = ps.buildPackages;
  # host compiler from nixpkgs, sources from our own pins so the seed and pkgs/ll/llvm agree,
  # unpacked by nixpkgs' nu and bsdtar (a new architecture has no previous seed)
  unpacker = pkgs.symlinkJoin {
    name = "unpacker";
    paths = [
      pkgs.nushell
      pkgs.libarchive
    ];
  };
  source =
    name:
    (import ../../../nix/sources.nix {
      inherit unpacker;
      system = buildSystem;
    } (../.. + "/${builtins.substring 0 2 name}/${name}/sources.toml"));
  llvmSource = source "llvm";
  # the seed compiles stage0 and stage1 for the build machine only (bootstrap/default.nix)
  targets =
    {
      x86_64 = "X86";
      aarch64 = "AArch64";
      riscv64 = "RISCV";
      loongarch64 = "LoongArch";
      powerpc64le = "PowerPC";
    }
    .${cpu};
  triple = ps.stdenv.hostPlatform.config;

  llvm = ps.stdenv.mkDerivation {
    pname = "seed-llvm";
    inherit (llvmSource) version;
    src = llvmSource.default;
    patches = [ ../../ll/llvm/upstream-x86-vastart-stack-probe.patch ];
    nativeBuildInputs = [
      pkgs.cmake
      pkgs.ninja
      pkgs.python3
    ];
    buildInputs = [
      ps.zlib
      ps.zstd
    ];
    dontUseCmakeConfigure = true;
    # a musl-static binary for the build machine runs there: configured as a native build. For
    # another cpu llvm builds its tblgen tools in a NATIVE sub-tree with the build machine's compiler
    configurePhase = ''
      cmake -S llvm -B build -G Ninja \
        -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=$out \
        -DCMAKE_C_COMPILER=$CC -DCMAKE_CXX_COMPILER=$CXX -DCMAKE_AR=$(command -v $AR) -DCMAKE_RANLIB=$(command -v $RANLIB) \
        ${pkgs.lib.optionalString cross "-DCMAKE_SYSTEM_NAME=Linux -DCMAKE_SYSTEM_PROCESSOR=${cpu} -DCROSS_TOOLCHAIN_FLAGS_NATIVE='-DCMAKE_C_COMPILER=${pkgs.stdenv.cc}/bin/cc;-DCMAKE_CXX_COMPILER=${pkgs.stdenv.cc}/bin/c++'"} \
        -DLLVM_ENABLE_PROJECTS="clang;lld" \
        -DLLVM_TARGETS_TO_BUILD="${targets}" \
        -DLLVM_HOST_TRIPLE=${triple} -DLLVM_DEFAULT_TARGET_TRIPLE=${triple} \
        -DLLVM_TOOL_LLVM_DRIVER_BUILD=ON \
        -DLLVM_BUILD_STATIC=ON -DLLVM_ENABLE_PIC=OFF -DLLVM_PARALLEL_LINK_JOBS=4 \
        -DLLVM_ENABLE_ZLIB=FORCE_ON -DLLVM_ENABLE_ZSTD=FORCE_ON -DLLVM_USE_STATIC_ZSTD=ON \
        -DLLVM_ENABLE_LIBXML2=OFF -DLLVM_ENABLE_TERMINFO=OFF -DLLVM_ENABLE_LIBEDIT=OFF -DLLVM_ENABLE_LIBPFM=OFF \
        -DLLVM_ENABLE_PLUGINS=OFF -DCLANG_PLUGIN_SUPPORT=OFF \
        -DLLVM_INCLUDE_TESTS=OFF -DLLVM_INCLUDE_BENCHMARKS=OFF -DLLVM_INCLUDE_EXAMPLES=OFF -DLLVM_INCLUDE_DOCS=OFF \
        -DCLANG_INCLUDE_TESTS=OFF -DCLANG_INCLUDE_DOCS=OFF -DCLANG_ENABLE_ARCMT=OFF -DCLANG_ENABLE_STATIC_ANALYZER=OFF \
        -DCLANG_TOOL_CLANG_REPL_BUILD=OFF -DCLANG_ENABLE_HLSL=OFF \
        -DCLANG_DEFAULT_LINKER=lld -DCLANG_DEFAULT_RTLIB=compiler-rt -DCLANG_DEFAULT_UNWINDLIB=libunwind \
        -DCLANG_DEFAULT_CXX_STDLIB=libc++ -DCLANG_DEFAULT_OBJCOPY=llvm-objcopy \
        -DLLVM_INSTALL_TOOLCHAIN_ONLY=ON \
        -DLLVM_TOOLCHAIN_TOOLS="llvm-ar;llvm-ranlib;llvm-nm;llvm-objcopy;llvm-strip;llvm-objdump;llvm-readelf;llvm-readobj;llvm-size;llvm-strings;llvm-cxxfilt"
    '';
    buildPhase = "ninja -C build -j$NIX_BUILD_CORES llvm-driver clang-resource-headers";
    # the multicall binary + the names it answers to (from the generated .def) + clang's resource headers
    installPhase = ''
      mkdir -p $out/bin $out/lib
      cp build/bin/llvm $out/bin/llvm
      $STRIP $out/bin/llvm
      for t in $(sed -n 's/^LLVM_DRIVER_TOOL("\([^"]*\)".*/\1/p' build/tools/llvm-driver/LLVMDriverTools.def); do
        case $t in clang|clang-*|lld) ln -sfn llvm $out/bin/$t ;; dsymutil) ;; *) ln -sfn llvm $out/bin/llvm-$t ;; esac
      done
      for n in clang++ clang-cpp ld.lld ar ranlib nm objcopy objdump strip readelf size strings c++filt; do
        case $n in clang*|*lld*) ln -sfn llvm $out/bin/$n ;; *) [ -e $out/bin/llvm-$n ] && ln -sfn llvm $out/bin/$n ;; esac
      done
      cp -r build/lib/clang $out/lib/clang
      ls $out/bin $out/lib/clang/*/include | head -40
    '';
    dontFixup = true;
  };

  nu = ps.nushell.override { additionalFeatures = _p: [ ]; };
  # bsdtar opens files by ANSI name: a tar entry's UTF-8 name survives with the process code page
  # UTF-8 (libgit2's tests/resources/status/这), which upstream's manifest can ask Windows for and
  # libarchive then has to read from GetACP()
  bsdtar =
    if !windows then
      ps.libarchive
    else
      ps.libarchive.overrideAttrs (o: {
        patches = (o.patches or [ ]) ++ [ ./libarchive-utf8-acp.patch ];
        postPatch = (o.postPatch or "") + ''
          substituteInPlace tar/bsdtar.exe.manifest --replace-fail \
            '<ws2:longPathAware>true</ws2:longPathAware>' \
            '<ws2:longPathAware>true</ws2:longPathAware><activeCodePage xmlns="http://schemas.microsoft.com/SMI/2019/WindowsSettings">UTF-8</activeCodePage>'
        '';
      });
  # nu has no ln/chmod/readlink and configure scripts need expr/tr/sed/... before anything is built
  toybox = ps.toybox.overrideAttrs (_o: {
    configurePhase = "cp ${../../to/toybox/toybox.config} .config; chmod +w .config; make oldconfig </dev/null >/dev/null";
  });

  # what glibc's and the GNU userland's own builds need beyond toybox: a POSIX sh, make, and the
  # GNU text tools their scripts are written for. bison+m4 because glibc ships only intl/plural.y
  inherit (ps) dash;
  tools = {
    make = ps.gnumake.override { guileSupport = false; };
    gawk = ps.gawk.override { interactive = false; };
    sed = ps.gnused;
    grep = ps.gnugrep.override { pcre2 = null; };
    m4 = ps.gnum4;
    inherit (ps) bison;
  };
  # glibc's build runs python scripts. No extension modules, no ensurepip: the stdlib as source
  python = ps.stdenv.mkDerivation {
    name = "seed-python";
    src = (source "cpython314").default;
    # everything that would want a library we do not ship
    preConfigure = ''
      cat > Modules/Setup.local <<EOF
      *disabled*
      _ctypes _ssl _hashlib _tkinter _curses _curses_panel _dbm _gdbm _lzma _bz2 zlib readline _sqlite3 _uuid nis ossaudiodev spwd _crypt _scproxy xxlimited xxlimited_35 _testcapi _testinternalcapi _testbuffer _testimportmultiple _testmultiphase _testsinglephase _testclinic _testexternalinspection _ctypes_test _xxtestfuzz
      EOF
    '';
    configureFlags = [
      "--disable-shared"
      "--without-ensurepip"
      "--disable-test-modules"
      "--without-doc-strings"
      "--without-pymalloc"
      "--with-static-libpython"
      "--without-readline"
      "--without-system-expat"
      "--with-pkg-config=no"
      "ac_cv_func_dlopen=no"
      "ac_cv_lib_dl_dlopen=no"
      "py_cv_module__ctypes=n/a"
      "ac_cv_file__dev_ptmx=yes"
      "ac_cv_file__dev_ptc=no"
      "ac_cv_buggy_getaddrinfo=no"
      "--with-build-python=${pkgs.python314}/bin/python3"
    ];
    env = {
      LDFLAGS = "-static";
      LINKFORSHARED = " ";
      MODULE_BUILDTYPE = "static";
      CFLAGS = "-O2 -w";
    };
    buildFlags = [ "python" ];
    installTargets = "bininstall libinstall inclinstall";
    postInstall = ''
      cd $out/lib/python3.*
      rm -rf test idlelib tkinter turtledemo ensurepip lib2to3 config-3* site-packages
      rm -rf $out/share $out/lib/pkgconfig $out/bin/idle* $out/bin/pydoc* $out/lib/libpython*.a $out/include
      find $out -name __pycache__ -prune -exec rm -rf {} +
      ${pkgs.lib.optionalString (
        !cross
      ) ''$out/bin/python3 -c "import sys, os, re, json, subprocess, argparse"''}
    '';
    dontFixup = true;
  };

  seed = pkgs.runCommand "seed-4-${system}" { } ''
    mkdir -p $out/bin $out/lib $out/share
    cp ${nu}/bin/nu ${bsdtar}/bin/bsdtar ${toybox}/bin/toybox ${dash}/bin/dash $out/bin/
    ln -s dash $out/bin/sh
    ${pkgs.lib.concatStringsSep "\n" (
      pkgs.lib.mapAttrsToList (n: p: "cp ${p}/bin/${n} $out/bin/") tools
    )}
    cp ${tools.bison}/bin/yacc $out/bin/ 2>/dev/null || true
    cp -r ${tools.bison}/share/bison $out/share/bison
    cp -L ${python}/bin/python3 $out/bin/python3
    cp -r ${python}/lib/python3.* $out/lib/
    # its applet links, without replacing the GNU tools already there
    cp -dn ${toybox}/bin/* $out/bin/
    ln -s ld.lld $out/bin/ld  # configure scripts probe for plain `ld`
    cp -a ${llvm}/bin/. $out/bin/
    cp -a ${llvm}/lib/clang $out/lib/
    chmod -R u+w $out
    ${pkgs.llvmPackages.llvm}/bin/llvm-strip $out/bin/nu $out/bin/bsdtar $out/bin/toybox $out/bin/dash $out/bin/python3 ${
      toString (map (n: "$out/bin/${n}") (builtins.attrNames tools))
    }
    ${pkgs.nukeReferences}/bin/nuke-refs $out/bin/*
  '';

  # rust's std for static mingw-w64 links `-lgcc_s`, which nixpkgs' static gcc lacks, so on
  # windows nu is linked dynamically and the seed carries its DLLs (windows looks beside the .exe)
  psWindows = import nixpkgs {
    localSystem = buildSystem;
    crossSystem.config = "${cpu}-w64-mingw32";
  };
  nuWindows = psWindows.nushell.override { additionalFeatures = _p: [ ]; };
  objdumpWindows = "${psWindows.stdenv.cc.bintools.bintools}/bin/${cpu}-w64-mingw32-objdump";
  binutilsWindows = "${psWindows.stdenv.cc.bintools.bintools}/bin/${cpu}-w64-mingw32";

  # The linux seeds' multicall llvm, for a windows build machine: from the same pinned source,
  # cross compiled with nixpkgs' mingw-w64 and linked statically, so it needs no gcc runtime
  # DLLs. Its default target is mingw-w64 (repkgs' `-windows-gnu`). No zlib or zstd: they are
  # only for compressed debug sections. tblgen is built for the build machine, as for another
  # cpu above
  llvmWindows = psWindows.stdenv.mkDerivation {
    pname = "seed-llvm";
    inherit (llvmSource) version;
    src = llvmSource.default;
    patches = [ ../../ll/llvm/upstream-x86-vastart-stack-probe.patch ];
    nativeBuildInputs = [
      pkgs.cmake
      pkgs.ninja
      pkgs.python3
    ];
    dontUseCmakeConfigure = true;
    configurePhase = ''
      cmake -S llvm -B build -G Ninja \
        -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=$out \
        -DCMAKE_C_COMPILER=$CC -DCMAKE_CXX_COMPILER=$CXX \
        -DCMAKE_AR=${binutilsWindows}-ar -DCMAKE_RANLIB=${binutilsWindows}-ranlib \
        -DCMAKE_RC_COMPILER=${binutilsWindows}-windres \
        -DCMAKE_SYSTEM_NAME=Windows -DCMAKE_SYSTEM_PROCESSOR=${cpu} \
        -DCROSS_TOOLCHAIN_FLAGS_NATIVE='-DCMAKE_C_COMPILER=${pkgs.stdenv.cc}/bin/cc;-DCMAKE_CXX_COMPILER=${pkgs.stdenv.cc}/bin/c++' \
        -DLLVM_ENABLE_PROJECTS="clang;lld" \
        -DLLVM_TARGETS_TO_BUILD="${targets}" \
        -DLLVM_HOST_TRIPLE=${cpu}-w64-windows-gnu -DLLVM_DEFAULT_TARGET_TRIPLE=${cpu}-w64-windows-gnu \
        -DLLVM_TOOL_LLVM_DRIVER_BUILD=ON \
        -DLLVM_BUILD_STATIC=ON -DLLVM_ENABLE_PIC=OFF -DLLVM_PARALLEL_LINK_JOBS=4 \
        -DLLVM_ENABLE_ZLIB=OFF -DLLVM_ENABLE_ZSTD=OFF \
        -DLLVM_ENABLE_LIBXML2=OFF -DLLVM_ENABLE_TERMINFO=OFF -DLLVM_ENABLE_LIBEDIT=OFF -DLLVM_ENABLE_LIBPFM=OFF \
        -DLLVM_ENABLE_PLUGINS=OFF -DCLANG_PLUGIN_SUPPORT=OFF \
        -DLLVM_INCLUDE_TESTS=OFF -DLLVM_INCLUDE_BENCHMARKS=OFF -DLLVM_INCLUDE_EXAMPLES=OFF -DLLVM_INCLUDE_DOCS=OFF \
        -DCLANG_INCLUDE_TESTS=OFF -DCLANG_INCLUDE_DOCS=OFF -DCLANG_ENABLE_ARCMT=OFF -DCLANG_ENABLE_STATIC_ANALYZER=OFF \
        -DCLANG_TOOL_CLANG_REPL_BUILD=OFF -DCLANG_ENABLE_HLSL=OFF \
        -DCLANG_DEFAULT_LINKER=lld -DCLANG_DEFAULT_RTLIB=compiler-rt -DCLANG_DEFAULT_UNWINDLIB=libunwind \
        -DCLANG_DEFAULT_CXX_STDLIB=libc++ -DCLANG_DEFAULT_OBJCOPY=llvm-objcopy \
        -DLLVM_INSTALL_TOOLCHAIN_ONLY=ON \
        -DLLVM_TOOLCHAIN_TOOLS="llvm-ar;llvm-ranlib;llvm-nm;llvm-objcopy;llvm-strip;llvm-objdump;llvm-readelf;llvm-readobj;llvm-size;llvm-strings;llvm-cxxfilt"
    '';
    buildPhase = "ninja -C build -j$NIX_BUILD_CORES llvm-driver clang-resource-headers";
    # As the linux seeds' llvm installs, with `.exe` names and symlinks to `llvm.exe`
    installPhase = ''
      mkdir -p $out/bin $out/lib
      cp build/bin/llvm.exe $out/bin/llvm.exe
      ${binutilsWindows}-strip $out/bin/llvm.exe
      for t in $(sed -n 's/^LLVM_DRIVER_TOOL("\([^"]*\)".*/\1/p' build/tools/llvm-driver/LLVMDriverTools.def); do
        case $t in clang|clang-*|lld) ln -sfn llvm.exe $out/bin/$t.exe ;; dsymutil) ;; *) ln -sfn llvm.exe $out/bin/llvm-$t.exe ;; esac
      done
      for n in clang++ clang-cpp ld.lld lld-link ar ranlib nm objcopy objdump strip readelf size strings c++filt; do
        case $n in clang*|*lld*) ln -sfn llvm.exe $out/bin/$n.exe ;; *) [ -e $out/bin/llvm-$n.exe ] && ln -sfn llvm.exe $out/bin/$n.exe ;; esac
      done
      cp -r build/lib/clang $out/lib/clang
    '';
    dontFixup = true;
  };
  # sh, coreutils, sed, awk and grep in one exe: what the bootstrap's configure scripts run under
  busyboxSource = source "busybox-w32";
  busyboxWindows = psWindows.stdenv.mkDerivation {
    pname = "seed-busybox-w32";
    inherit (busyboxSource) version;
    src = busyboxSource.default;
    depsBuildBuild = [ psWindows.buildPackages.stdenv.cc ];
    # busybox's sh runs its own applets ahead of PATH, so without this a script's `make` would be
    # pdpmake, which lacks the VPATH automake's Makefiles need, and not GNU make
    configurePhase = ''
      make HOSTCC=cc mingw64_defconfig
      sed -i 's/^CONFIG_MAKE=y/# CONFIG_MAKE is not set/; s/^CONFIG_PDPMAKE=y/# CONFIG_PDPMAKE is not set/' .config
      make HOSTCC=cc oldconfig </dev/null
    '';
    makeFlags = [
      "HOSTCC=cc"
      "CROSS_COMPILE=${cpu}-w64-mingw32-"
    ];
    enableParallelBuilding = true;
    installPhase = "install -Dm755 busybox.exe $out/bin/busybox.exe";
    dontFixup = true;
  };
  # busybox's own make lacks VPATH, which automake's Makefiles need
  makeWindows = (psWindows.gnumake.override { guileSupport = false; }).overrideAttrs (_o: {
    hardeningDisable = [ "format" ];
  });
  seedWindowsClosure = pkgs.closureInfo {
    rootPaths = [
      nuWindows
      llvmWindows
      makeWindows
    ];
  };

  # nu and bsdtar, what nix/sources.nix's fetch-and-unpack derivations run (`fetchCommon`),
  # and llvm, the compiler. Then, until nothing is added, every DLL a binary in bin/ imports
  # that their closure has (the system's own, KERNEL32.dll and such, it does not). Executable
  # bits stay, as in the linux seeds: Nix on Windows keeps them in an NTFS stream, so the nar
  # round-trips there
  seedWindows = pkgs.runCommand "seed-4-${system}" { } ''
    mkdir -p $out/bin $out/lib
    cp ${nuWindows}/bin/nu.exe ${bsdtar}/bin/bsdtar.exe $out/bin/
    cp -a ${llvmWindows}/bin/. $out/bin/
    cp -a ${llvmWindows}/lib/clang $out/lib/
    chmod -R u+w $out
    cp ${busyboxWindows}/bin/busybox.exe ${makeWindows}/bin/make.exe $out/bin/
    for a in sh bash awk sed grep egrep fgrep cat cp mv rm mkdir rmdir ls ln chmod test '[' expr tr \
      sort uniq head tail cut wc basename dirname env printf echo touch find xargs install uname \
      cmp diff tee sleep true false date od mktemp pwd realpath readlink which patch gzip xz; do
      ln -s busybox.exe "$out/bin/$a.exe"
    done
    while :; do
      added=
      for f in $out/bin/*; do
        for dll in $(${objdumpWindows} -p $f | sed -n 's/^\s*DLL Name: //p'); do
          [ -e $out/bin/$dll ] && continue
          src=
          for p in $(cat ${seedWindowsClosure}/store-paths); do
            if [ -e $p/bin/$dll ]; then
              src=$p/bin/$dll
              break
            fi
          done
          [ -n "$src" ] || continue
          cp $src $out/bin/
          chmod u+w $out/bin/$dll
          added=1
        done
      done
      [ -n "$added" ] || break
    done
    ls -l $out/bin
  '';
  seed' = if windows then seedWindows else seed;

  nar = pkgs.runCommand "${seed'.name}.nar.xz" { nativeBuildInputs = [ pkgs.nix ]; } ''
    mkdir $out
    nix-store --dump ${seed'} | ${pkgs.xz}/bin/xz -T$NIX_BUILD_CORES -9e > $out/${seed'.name}.nar.xz
    # what sources.toml pins: hash of the unpacked tree (fetchurl unpack=true is recursive/NAR-hashed)
    nix-hash --type sha256 --to-sri $(nix-store --dump ${seed'} | sha256sum | cut -d' ' -f1) > $out/nar-hash
  '';
in
{
  inherit
    llvm
    nu
    bsdtar
    toybox
    dash
    python
    seed
    seedWindows
    busyboxWindows
    makeWindows
    nar
    ;
  inherit (tools)
    make
    gawk
    sed
    grep
    m4
    bison
    ;
}
