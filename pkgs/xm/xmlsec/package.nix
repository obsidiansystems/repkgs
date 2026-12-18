# XML Security Library (XML Signature and Encryption). For MSVC only so far, where LibreOffice
# takes it from the system: the core library and the Windows CNG backend, which upstream builds
# with nmake (win32/), through a CMake build of the same sources instead
{ package, pkgs }:
package {
  name = "xmlsec";
  platforms.abi = [ "msvc" ];
  uses = [ "cmake" ];
  patches = [
    ./cmake.patch
    # LibreOffice's (tdf#171018): the private key of a certificate without key properties
    ./mscng-privkey-without-key-spec.patch
  ];
  dependencies = [ pkgs.libxml2 ];
  tests.run = false; # the tests are upstream's nmake and shell scripts
}
