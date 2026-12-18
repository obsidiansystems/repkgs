# Markdown parser in C, and its HTML renderer
{ package }:
package {
  name = "md4c";
  uses = [ "cmake" ];
  bin = [ "md2html" ];
}
