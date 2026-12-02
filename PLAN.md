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

## Plan

Milestones in order. Each lists what it needs from Nix and from repkgs.

1. **Fetch and unpack a source on Windows** (`tests/windows/fetch.nix`).
   - Nix: builtin builders and fixed-output derivations in the Windows builder; the
     system CA store for `builtin:fetchurl`; NARs unpacked into the store (temp dir
     locks, read-only `deletePath`). Done, on the Nix branch. Still needed: the nar
     `executable` bit (step 2).
   - repkgs: a `x86_64-windows` seed with `nu.exe` and `bsdtar.exe`
     (`pkgs/se/seed/build.nix`), built, uploaded and pinned in
     `pkgs/se/seed/sources.toml`; `uptrack` unpack without `chmod`.
2. **The `executable` bit on Windows** (Nix). NARs made on Unix mark files executable;
   Windows has no such bit, so the unpacked tree re-serialises without the markers and
   misses its pinned hash. Plan: record it in an NTFS alternate data stream when
   restoring, and report it from `lstat`/the source accessor when dumping. Seeds made
   for Windows avoid it by clearing the bits (`build.nix` does), sources cannot.
3. **Floating content-addressed derivations in the Windows builder** (Nix). Every
   package and bootstrap stage is one.
4. **A Windows toolchain in the seed** (repkgs): add the multicall `llvm.exe` (clang,
   lld, the object tools) targeting `x86_64-w64-windows-gnu`, cross compiled like the
   linux seeds' `llvm`.
5. **The bootstrap on a Windows build machine** (repkgs): `bootstrap/` builds glibc,
   musl and Linux headers in stage0/stage1, `jig` is Linux-only, `mkStage` joins `PATH`
   with `:`, and `nix/set.nix` takes the build machine to be `forSystem system "glibc"`
   and `buildPkgs` to be `platform = system` (there is no `x86_64-windows` platform,
   only `x86_64-windows-gnu`/`-msvc`). Needs a design: what stage0 is when the seed's
   clang can already target mingw-w64.
6. **Dynamic derivations and recursive Nix on Windows** (Nix), which the lock-file
   fetchers (`nix/fetch.nix`, cargo/npm/…) need.

## Dev loop for Nix (John's)

- Incremental cross build in the Nix worktree: `nix print-dev-env
  .#cross-x86_64-w64-mingw32` once, then configure `build-windows/` with
  `mesonBuildDir=build-windows` and `-Doptimization=0`, and `ninja` from then on.
- Copy only the changed, debug-stripped `nix.exe`/`libnix*.dll` to
  `C:\Users\jcericson\nix-dev\bin` (third-party DLLs copied once). A separate directory
  from `.local\bin`, so it does not replace anyone's Nix.
- `%APPDATA%\nix\config\nix.conf` on the box enables `nix-command ca-derivations
  dynamic-derivations recursive-nix`, what repkgs wants.

## Findings

- Static mingw-w64 `nu` does not build with nixpkgs: rust's `std` links `-lgcc_s`,
  which the static gcc lacks. Static `libarchive` builds. Trying a dynamically linked
  `nu` with its DLLs beside it in the seed.
- The `tmp-*/x` rename (below) does not reproduce with the Nix branch:
  `builtins.fetchTarball` of the nix 2.30.0 tarball and the nixpkgs 25.05 `.zip` both
  work. Probably the temp dir lock fix. Not yet re-checked: the same rename on a
  fixed-output hash mismatch.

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
