{
  package,
  pkgs,
  buildPkgs,
}:
package {
  name = "libtpms";
  uses = [ "autotools" ];
  # a GitHub archive: no generated configure
  phases.before."autotools.configure" = [
    {
      name = "autoreconf";
      # aclocal only searches runtime dependencies' macros (ACLOCAL_PATH), so name the tools'
      run = ''
        let macros = [libtoolize pkgconf] | each {|t| tool $t | path dirname -n 2 | path join share aclocal }
        do { cd $c.src; ^autoreconf -fi ...($macros | each {|d| [-I $d] } | flatten) }
      '';
    }
  ];
  buildDependencies = [
    buildPkgs.autoconf
    buildPkgs.automake
    buildPkgs.libtool
    buildPkgs.pkgconf
    buildPkgs.perl # pod2man, for the man pages
  ];
  dependencies = [ pkgs.openssl ];
  autotools.flags = [ "--with-openssl" ];
}
