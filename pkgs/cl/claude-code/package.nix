# Claude Code, Anthropic's coding agent CLI, as Anthropic builds it: one self-contained executable
# (the JavaScript bundled with its runtime), for Windows x64. Not open source, so not built here:
# proprietary, stays out of the public cache.
{
  package,
  fetch,
  sources,
}:
package {
  name = "claude-code";
  platforms.os = [ "windows" ];
  platforms.cpu = [ "x86_64" ];
  # upstream's executable as it is: no DWARF to split off. Not `prebuilt`, which is for ELF (it
  # brings the tools that implant our dynamic linker); a PE needs nothing of the sort
  debug = false;
  # a bare executable, not an archive: alone in a directory for the build to copy
  source = fetch.file {
    name = "claude-code-${sources.version}-source";
    file = sources.fetch "x86_64-windows";
    as = "claude.exe";
  };
  install."bin/claude.exe" = "claude.exe";
  bin = [ "claude" ];
  tests.version = true;
}
