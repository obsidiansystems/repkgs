{
  package,
  pkgs,
  platform,
  lib,
}:
package (
  {
    name = "libpng";
    uses = [ "cmake" ];
    # upstreamable: generated under NOT WIN32, installed under NOT CMAKE_HOST_WIN32
    patches = [ ./upstream-cmake-install-pc-when-generated.patch ];
    cmake.defs = {
      PNG_STATIC = false;
      PNG_TOOLS = true;
    };
    dependencies = [ pkgs.zlib ];
  }
  # the CMake build writes libpng.pc for neither MSVC nor clang over its ABI, and for those it
  # names the library libpng16.lib. The .pc, for pkg-config users such as freetype's meson build
  // lib.on (platform.abi == "msvc") {
    phases.after."cmake.install" = [
      {
        name = "msvc-pc";
        run = ''
          let v = $c.spec.version
          let abi = ($v | split row . | take 2 | str join "")
          let pc = ([
            $"prefix=($c.out | str replace -a '\' '/')" "libdir=''${prefix}/lib" $"includedir=''${prefix}/include/libpng($abi)" ""
            "Name: libpng" "Description: Loads and saves PNG files" $"Version: ($v)" "Requires.private: zlib"
            $"Libs: -L''${libdir} -llibpng($abi)" "Cflags: -I''${includedir}"
          ] | str join "\n")
          mkdir $"($c.out)/lib/pkgconfig"
          $pc | save -f $"($c.out)/lib/pkgconfig/libpng($abi).pc"
          $pc | save -f $"($c.out)/lib/pkgconfig/libpng.pc"
        '';
      }
    ];
  }
)
