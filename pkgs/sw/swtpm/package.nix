{
  package,
  pkgs,
  buildPkgs,
}:
package {
  name = "swtpm";
  uses = [ "autotools" ];
  # swtpm_setup finds swtpm_localca and its profiles relative to itself; samples/ (example
  # configs naming absolute paths, and wrappers) is left out, swtpm_setup has defaults
  patches = [ ./relocatable.patch ];
  # a GitHub archive: no generated configure
  phases.before."autotools.configure" = [
    {
      name = "autoreconf";
      # aclocal only searches runtime dependencies' macros (ACLOCAL_PATH), so name the tools'
      run = ''
        let macros = [libtoolize pkgconf] | each {|t| tool $t | path dirname -n 2 | path join share aclocal }
        # configure.ac names an m4/ the archive lacks (autogen.sh makes it)
        do { cd $c.src; mkdir m4; ^autoreconf -fi ...($macros | each {|d| [-I $d] } | flatten) }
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
  dependencies = [
    pkgs.libtpms
    pkgs.json-glib
    pkgs.glib
    pkgs.openssl
    pkgs.libseccomp
    pkgs.libtasn1
    pkgs.gmp # swtpm_localca
  ];
  autotools.flags = [
    "--without-gnutls" # only swtpm_cert, endorsement key certificates
    "--sysconfdir=/etc" # the machine's swtpm_setup.conf etc.
    "--localstatedir=/var" # the machine's TPM state
    "--disable-tests" # they want expect, tcsd, netstat or ss and the network
  ];
  tests.run = false;
}
