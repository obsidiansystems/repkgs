# TightVNC's server for Windows (tvnserver), from its Visual Studio projects: a service that speaks
# to the Service Control Manager itself and shows the console session
{ package }:
package {
  name = "tightvnc";
  platforms.libc = [ "msvc" ];
  uses = [ "vcxproj" ];
  # the server; its ProjectReferences bring in the libraries it links (zlib and libjpeg included)
  vcxproj.projects = [ "tvnserver/tvnserver.vcxproj" ];
  phases.before."vcxproj.configure" = [
    "tightvnc.properties"
    "tightvnc.messages"
    "tightvnc.reencode"
    "tightvnc.options"
    "tightvnc.clang"
    "tightvnc.libs"
  ];
  phases.after."vcxproj.install" = [ "tightvnc.layout" ];
  tests.run = false;
  tests.version = false; # no --version: it starts the server
}
