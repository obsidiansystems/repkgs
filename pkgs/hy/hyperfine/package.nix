{
  package,
  platform,
  on,
}:
package {
  name = "hyperfine";
  uses = [ "cargo" ];
  # these benchmark `findstr` and `more` on Windows, programs of the system the build has not on PATH
  cargo.skipTests = on (platform.os == "windows") [
    "can_pass_input_to_command_from_a_file"
    "windows_quote_args"
  ];
}
