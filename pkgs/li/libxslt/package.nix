{
  package,
  pkgs,
}:
package {
  name = "libxslt";
  uses = [ "autotools" ];
  autotools.flags = [
    "--without-python"
    # EXSLT's crypto functions would take libgcrypt
    "--without-crypto"
  ];
  dependencies = [ pkgs.libxml2 ];
}
