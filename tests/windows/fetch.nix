# Fetch and unpack a source on a windows build machine, the first thing the set needs there and
# all a windows seed can do so far: the seed (pkgs/se/seed/sources.toml, built by build.nix
# with `--argstr system x86_64-windows`) comes by builtin:fetchurl, then nix/sources.nix's
# fetch-and-unpack derivation runs its nu.exe and bsdtar.exe. nix/set.nix still assumes a linux
# build machine, so this goes around it.
#   nix-build tests/windows/fetch.nix            (on windows)
#   nix-build tests/windows/fetch.nix --argstr seed <store path base name of an unpacked windows seed>
{
  system ? "x86_64-windows",
  # null: fetched from sources.toml, as bootstrap/default.nix does. Otherwise a store path's base
  # name (`<hash>-seed`): no store dir, which is not fixed on windows
  seed ? null,
  # any package's sources.toml with a plain archive as its default source
  source ? ../../pkgs/zl/zlib/sources.toml,
}:
let
  seedPath =
    if seed == null then
      ((import ../../nix/sources.nix { unpacker = null; }) ../../pkgs/se/seed/sources.toml).fetch system
    else
      builtins.storePathBaseName seed;
in
(
  (import ../../nix/sources.nix {
    unpacker = seedPath;
    inherit system;
  })
    source
).default
