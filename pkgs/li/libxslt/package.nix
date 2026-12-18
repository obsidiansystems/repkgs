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
  phases.after."autotools.install" = [
    {
      # a legacy sh fragment of absolute -L/-I paths; pkg-config and xslt-config carry the same
      name = "drop-xsltconf";
      run = "rm $\"($c.out)/lib/xsltConf.sh\"";
    }
  ];
}
