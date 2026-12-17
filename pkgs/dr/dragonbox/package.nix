# float-to-string conversion (Ryu-like shortest round trip), header-only as installed here
{ package }:
package {
  name = "dragonbox";
  uses = [ "cmake" ];
  cmake.defs.DRAGONBOX_INSTALL_TO_CHARS = false; # the to_chars library, which the build phase would make
  phases.remove = [
    "cmake.build"
    "cmake.test"
  ];
  # the headers go to include/dragonbox-<version>/, which users without the cmake package (and so
  # without its include path) do not look in: dragonbox/ beside that as well
  phases.after."cmake.install" = {
    name = "include-dragonbox";
    run = ''^ln -s $"dragonbox-($c.spec.version)/dragonbox" $"($c.out)/include/dragonbox"'';
  };
}
