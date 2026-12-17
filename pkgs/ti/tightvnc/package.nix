# TightVNC's server for Windows (tvnserver), from its Visual Studio projects: a service that speaks
# to the Service Control Manager itself and shows the console session
{ package }:
package {
  name = "tightvnc";
  platforms.libc = [ "msvc" ];
  uses = [ "vcxproj" ];
  # the server; its ProjectReferences bring in the libraries it links (zlib and libjpeg included)
  vcxproj.projects = [ "tvnserver/tvnserver.vcxproj" ];
  # every project's Release|x64 is <CharacterSet>Unicode</CharacterSet>, which builder/msbuild.nu
  # does not read
  cc.cflags = [
    "-DUNICODE"
    "-D_UNICODE"
  ];
  phases.before."vcxproj.configure" = [ "tightvnc.properties" ];
  tests.run = false;
  tests.version = false; # no --version: it starts the server
}
