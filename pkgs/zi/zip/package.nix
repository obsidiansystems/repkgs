# Info-ZIP 3.0 (2008). unix/configure probes with K&R test programs a current compiler rejects
# and then claims glibc lacks memset, mktemp, dirent …, so the flags are given directly. On
# Windows win32/makefile.gcc, without its 32-bit x86 assembly.
{ package, platform }:
let
  windows = platform.os == "windows";
  # what a current clang needs to take 1990s C
  oldC = "-std=gnu89 -Wno-implicit-int -Wno-implicit-function-declaration -Wno-deprecated-non-prototype";
in
package {
  name = "zip";
  # glibc's fortified printf macro hid these from -Wformat-security
  patches = [
    ./upstream-format-security.patch
  ]
  # Windows: the NUL device is no terminal, and the C runtime does its own 64-bit seeks
  ++ (
    if windows then
      [
        ./win32-nul-not-a-tty.patch
        ./win32-fseeki64.patch
      ]
    else
      [ ]
  );
  phases = [
    {
      name = "build";
      run =
        if windows then
          # -include windows.h: before zip.h's `#define CR 13`, as mingw-w64's winnt.h has a
          # bit-field of that name
          ''
            (x make -f win32/makefile.gcc zip.exe CC=cc LD=cc RC=windres
              "LOCAL_ZIP=-DNO_ASM -include windows.h ${oldC}" OBJA= CRCA_O= CRCAUO= $"-j($c.njobs)")
          ''
        else
          ''
            let cflags = "-O2 -I. -DUNIX -DUIDGID_NOT_16BIT -DLARGE_FILE_SUPPORT -DUNICODE_SUPPORT -DHAVE_DIRENT_H -DHAVE_TERMIOS_H ${oldC}"
            x make -f unix/Makefile zip CC=cc "CPP=cc -E" $"CFLAGS=($cflags)" OCRCU8=crc32_.o LFLAGS2= $"-j($c.njobs)"
          '';
    }
  ];
  install."bin/zip${if windows then ".exe" else ""}" = "zip${if windows then ".exe" else ""}";
  tests.version = "-v";
}
