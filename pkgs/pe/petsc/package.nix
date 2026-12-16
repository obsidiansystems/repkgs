# PETSc, serial: no MPI (its MPIUNI stand-in), on openblas, with Fortran bindings from LLVM
# flang. For Delft3D FM's solver, whose code assumes PETSc. Configured by PETSc's own Python
# script, which downloads nothing here
{
  package,
  pkgs,
  buildPkgs,
}:
package {
  name = "petsc";
  uses = [ "make" ];
  make.configureFlags = [
    "--with-mpi=0"
    "--with-debugging=0"
    "--with-shared-libraries=1"
    "--with-x=0"
    "--with-cc=cc"
    "--with-cxx=c++"
    "--with-fc=${pkgs.flang-rt}/bin/flang"
    "--with-blaslapack-lib=-L${pkgs.openblas}/lib -lopenblas"
  ];
  # PETSc writes its prefix into its configuration headers and its makefile machinery for
  # users' own Makefiles. Dependents here use petsc.pc, which repkgs relativizes, so the
  # examples, the reconfigure script and the doc rules go, and the rest names no prefix
  # the same in the headers configure generates, before anything compiles them into libpetsc
  # (PETSC_DIR, PETSC_LIB_DIR, the configure and machine info strings)
  phases.after."make.configure" = [
    {
      name = "unprefix-headers";
      run = ''
        for f in (glob "arch-*/include/*.h") {
          let text = (open --raw $f | decode utf-8)
          if ($text | str contains $c.out) {
            $text | str replace -a $c.out "/petsc-prefix-not-recorded" | save -f $f
          }
        }
      '';
    }
  ];
  phases.after."make.install" = [
    {
      name = "unprefix";
      run = ''
        rm -rf $"($c.out)/share/petsc/examples"
        rm -f ...(glob $"($c.out)/lib/petsc/conf/reconfigure-*.py") $"($c.out)/lib/petsc/conf/rules_doc.mk"
        for f in (glob $"($c.out)/{include,lib/petsc/conf}/**/*" | where { ($in | path type) == file }) {
          let text = (open --raw $f | decode utf-8)
          if ($text | str contains $c.out) {
            $text | str replace -a $c.out "/petsc-prefix-not-recorded" | save -f $f
          }
        }
      '';
    }
  ];
  tests.run = false; # its checks run example programs through mpiexec
  tests.version = false; # a library
  dependencies = [ pkgs.openblas ];
  buildDependencies = [ buildPkgs.cpython ];
}
