# C++ unit testing framework
{
  package,
  platform,
  lib,
}:
let
  msvc = platform.abi == "msvc";
in
package (
  {
    name = "cppunit";
    uses = [ (if msvc then "vcxproj" else "autotools") ];
  }
  // lib.on (!msvc) {
    autotools.flags = [ "--disable-doxygen" ];
  }
  # configure and libtool do not know the msvc ABI: upstream's Visual Studio project for the DLL
  # (cppunit_dll.dll, cppunit_dll.lib). The project installs no headers and there is no .pc, which
  # configure would write. Users of the DLL define CPPUNIT_DLL
  // lib.on msvc {
    # what LibreOffice's Windows build does to its own cppunit
    patches = [ ./no-windows-h.patch ];
    vcxproj.projects = [ "src/cppunit/cppunit_dll.vcxproj" ];
    vcxproj.properties = {
      Configuration = "Release";
      Platform = "x64";
    };
    phases.after."vcxproj.install" = [
      {
        name = "headers-pc";
        run = ''
          mkdir $"($c.out)/include" $"($c.out)/lib/pkgconfig"
          ^cp -r $"($c.src)/include/cppunit" $"($c.out)/include/"
          glob $"($c.out)/include/**/Makefile.*" | each { rm $in } | ignore
          (open --raw $"($c.src)/cppunit.pc.in"
            | str replace '@prefix@' ($c.out | str replace -a '\' '/') | str replace '@exec_prefix@' "''${prefix}"
            | str replace '@libdir@' "''${exec_prefix}/lib" | str replace '@includedir@' "''${prefix}/include"
            | str replace '@VERSION@' $c.spec.version | str replace '-lcppunit' '-lcppunit_dll' | str replace '@LIBADD_DL@' ""
            | str replace '-I''${includedir}' '-I''${includedir} -DCPPUNIT_DLL'
            | save -f $"($c.out)/lib/pkgconfig/cppunit.pc")
        '';
      }
    ];
  }
)
