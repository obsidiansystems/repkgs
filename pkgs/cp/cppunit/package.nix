# C++ unit testing framework
{ package }:
package {
  name = "cppunit";
  uses = [ "autotools" ];
  autotools.flags = [ "--disable-doxygen" ];
}
