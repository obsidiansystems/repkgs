# spell checker and morphological analyser library
{ package }:
package {
  name = "hunspell";
  uses = [ "autotools" ];
  patches = [ ./relocatable.patch ];
  autotools.flags = [
    "--disable-nls"
    "--without-ui"
    "--without-readline"
  ];
}
