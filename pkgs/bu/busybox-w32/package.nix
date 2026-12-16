# busybox-w32: sh and a POSIX userland as one native Windows exe. Programs that run `sh` at run
# time (git for aliases, hooks and transports) depend on it, as Git for Windows ships its own
{
  package,
}:
package {
  name = "busybox-w32";
  source = "github";
  platforms.os = [ "windows" ];
  platforms.cross = false;
  uses = [ "make" ];
  # kconfig passes gettext's result as a format: fprintf(stderr, _("..."))
  cc.hardening.format = false;
  # mingw64_defconfig names x86_64-w64-mingw32- tools, and unprefixed ar and friends would be
  # busybox's own applets
  make.flags = [
    "CROSS_COMPILE="
    "WINDRES=windres"
    "HOSTCC=cc"
    "CC=cc"
    "AR=llvm-ar"
    "NM=llvm-nm"
    "STRIP=llvm-strip"
    "OBJCOPY=llvm-objcopy"
    "SKIP_STRIP=y"
  ];
  phases.replace."make.configure" = {
    name = "configure";
    run = ''
      # what its version string reads, as frippery.org's tarballs carry it
      $"FRP-6354-g5f09fb446\n" | save -f .frp_describe
      x make HOSTCC=cc mingw64_defconfig
    '';
  };
  tests.run = false;
  # a copy per applet name, as the store keeps no symlinks on Windows: busybox picks the applet
  # from its file name. sh for git and builds, less as git's default pager
  phases.replace."make.install" = {
    name = "install";
    run = ''
      mkdir $"($c.out)/bin"
      for n in [busybox sh less] { cp busybox.exe $"($c.out)/bin/($n).exe" }
    '';
  };
  # it prints "BusyBox v1.39.0.git-6354-g5f09fb446", never the FRP- name the pin has
  tests.version = false;
}
