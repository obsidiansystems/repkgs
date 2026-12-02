# Windows demo: who is doing what

Goal: repkgs evaluating and building natively on Windows Nix, on the shared EC2 box
(`i-091a84a47b2830ede`, `ssh jcericson@18.206.171.108` / `ssh amaanq@18.206.171.108`).

Edit this file before starting something, so the two of us (and our agents) do not
fix the same bug twice. That already happened once: both sides fixed the temp dir
lock, read-only `deletePath` and the fetchurl CA bundle on 2026-12-02.

## Branches

| repo | branch | what |
|---|---|---|
| obsidiansystems/nix | `windows-slop-fixes` | Windows Nix fixes, meant for upstream |
| obsidiansystems/repkgs | `windows-slop-fixes` | repkgs changes for a Windows build machine, and this file |

## John

- Nix: builtin builders on a thread, fixed-output derivations, system CA store for
  `builtin:fetchurl`, no directory locks for store temp dirs, read-only and symlink
  aware `deletePath`.
- repkgs: the `x86_64-windows` seed (`pkgs/se/seed/build.nix`, static mingw-w64 `nu`
  and `bsdtar`), and `tests/windows/fetch.nix`, which fetches the seed and unpacks
  zlib's source. Next: upload the seed and pin it in `pkgs/se/seed/sources.toml`.
- Now (Nix): the `tmp-*/x` rename sharing violation under "Known open". Also hit when a
  fixed-output derivation's hash mismatches, where it hides the `hash mismatch` error.
- Next (Nix): keep the nar `executable` bit on Windows, e.g. in an NTFS alternate data
  stream. Without it any unpacked tree with executables in it (zlib's `configure`, most
  sources) hashes differently on Windows than the `sources.toml` pin.

## Amaan

- Nix: floating content-addressed derivations in the Windows builder (fallback
  scratch path plus `inputRewrites` in args, env and structured-attrs files). Every
  repkgs package and bootstrap stage needs this.
- repkgs: `uptrack` unpack skips `chmod` where there is none.
- Next: run `tests/windows/fetch.nix` on the box against the Nix branch, then look at
  the first bootstrap stage on a Windows build machine.

## Known open

- Adding a large tree to the store at eval time (`builtins.fetchTarball` of a 30 MB
  zip) fails renaming `tmp-*/x` into place with a sharing violation. Builds avoid that
  path. Owner: John.
- After fetching, the bootstrap assumes a Linux build machine: stage0 and stage1 build
  glibc, musl and Linux headers, jig is written for Linux, and `mkStage` joins `PATH`
  with `:`. Owner: nobody yet.
