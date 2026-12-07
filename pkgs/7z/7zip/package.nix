# 7zz, the one archiver that reads .msi (OLE compound files) and .cab: the windows-sdk assemble
# step unpacks Microsoft's installers with it
{ package }:
package {
  name = "7zip";
  # the clang makefiles are the unix build, windows has its own nmake ones. Their MinGW mode
  # (IS_MINGW) builds with clang too, and MSYSTEM picks rm -f and mkdir -p over del and mkdir
  phases = [
    {
      name = "build";
      run = ''
        cd CPP/7zip/Bundles/Alone2
        let arch = ({x86_64: "_x64", aarch64: "_arm64"} | get -o $c.platform.cpu | default "")
        let mingw = (if $c.platform.os == "windows" { [IS_MINGW=1 MSYSTEM=MINGW64 RC=windres] } else { [] })
        x make $"-j($c.njobs)" -f $"../../cmpl_clang($arch).mak" CC=cc CXX=c++ DISABLE_RAR_COMPRESS=true USE_ASM= "CFLAGS_WARN_WALL=-Wall -Wextra" LFLAGS_STRIP= "CFLAGS_DEBUG=-g -DNDEBUG" $"O=($c.build)" ...$mingw
        install-bins $c.build [$"7zz($c.platform.ext.exe)"]
      '';
    }
  ];
  bin = [ "7zz" ];
  tests.version = "7zz --help";
}
