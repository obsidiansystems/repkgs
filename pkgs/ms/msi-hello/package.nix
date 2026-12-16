# A minimal Windows Installer database written and read back with the pure-Rust `msi` crate: a
# small check that cargo, vendored crates and linking work, on Windows above all.
# `msi-hello <file.msi>` creates the file and lists its summary, tables and properties
{ package }:
package {
  name = "msi-hello";
  version = "0.1.0";
  source = ./src;
  uses = [ "cargo" ];
  # needs an argument, and prints no version
  tests.version = false;
}
