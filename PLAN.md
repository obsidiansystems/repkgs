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

## John from Linux

Done:

- Nix: builtin builders on a thread, fixed-output derivations, system CA store for
  `builtin:fetchurl`, no directory locks for store temp dirs, read-only and symlink
  aware `deletePath`.
- repkgs: the `x86_64-windows` seed (`pkgs/se/seed/build.nix`: `nu` and `bsdtar` for
  mingw-w64, executable bits cleared so the nar round-trips on Windows), and
  `tests/windows/fetch.nix`, which fetches the seed and unpacks zlib's source.

Now:

- repkgs + wfvm: milestone 7, WFVM on repkgs, on a `repkgs` branch of
  `obsidiansystems/wfvm`. Packaged so far (built with repkgs' own Nix, `nix/nix`, on a
  private local store, as the dev machine's daemon lacks repkgs' features), every tool
  WFVM runs: `socat`, `sshpass`, `openssh` (made relocatable), `mtools`, `wimlib`,
  `swtpm` with `libtpms`, `json-glib`, `libtasn1`, and `ovmf` (Debian's build, with the
  secure boot images; building EDK2 later). Along the way `automake` and `libtool`,
  relocatable like `autoconf`, for GitHub archives without a generated configure.
  Instead of packaging: `p7zip` → repkgs' `7zz`; `guestfs-tools`, used only for
  `virt-make-fs --partition --type=fat` → `mtools` plus `sfdisk`. Deferred: `cdrkit`, only
  for legacy BIOS installs; `expect`, only for the MSYS2 layer. The port: branch `repkgs`
  of `obsidiansystems/wfvm`, where `wfvm/repkgs.nix` gives the rest of WFVM, unchanged, a
  nixpkgs-shaped `pkgs` from repkgs (trivial builders and the bits of `lib` written out;
  `7z` is `7zz`; `virt-make-fs` an mtools + sfdisk script; `OVMF` repkgs' `ovmf`). The
  image build evaluates, and everything up to the Windows ISO builds: `autounattend.xml`,
  and `bootstrap-win-pkgs.img` (repkgs' qemu, the bundle installer cross compiled with
  repkgs' go, the virtio drivers). Next: a full image build, which needs a Windows 11 ISO
  added to the store and a KVM machine; then WFVM on Windows itself (QEMU for Windows, no
  KVM). Built in a local worktree with e53bbcd reverted (see "Known open"); nothing of
  that revert is pushed.
- Done: milestone 4, `llvm.exe` (clang 23.1.1, lld, object tools) in the Windows
  seed, static mingw-w64, defaulting to `x86_64-w64-windows-gnu`; tool names are
  symlinks to it; executable bits kept (Nix's NTFS stream round-trips them). 48 MB nar,
  unpacked hash `sha256-qFnPxXQejQiEDlrO7nweRSeIyjDH9gIW18AfhBvP7GE=`, verified on the
  box. With only the seed there: `clang -c` makes a COFF object, `llvm-dlltool` a
  kernel32 import lib, `ld.lld` links them, and the exe runs. No libc headers or CRT
  yet, as in the linux seeds: the bootstrap's job.
- repkgs: the Windows seed builds (`-A nar --argstr system x86_64-windows`): `nu.exe`
  (linked dynamically, since static mingw-w64 rust's `std` wants `-lgcc_s`) and static
  `bsdtar.exe`, which import only system DLLs. 15 MB nar, unpacked hash
  `sha256-MqdH8DecUl8XtkdQ9R7jm7lcJ5CMassRlF1tlep72j8=`. Testing it on the box from a
  `file://` copy, then upload it and pin it in `pkgs/se/seed/sources.toml`.
- Done: `tests/windows/fetch.nix` builds zlib's source on the box, matching its pinned
  hash (`v60p456c…-zlib-1.3.2`): the Windows seed's `nu.exe` downloads, `bsdtar.exe`
  extracts, Nix registers and verifies. With a locally built seed for now (`--argstr seed
  h8sg58lk…-seed`); next is uploading the seed and pinning it in `sources.toml`.
- Done: the executable bit on Windows. Nix keeps it as an empty `file:nix-executable`
  NTFS stream: `RestoreSink` writes it, `lstat`/`fstat` report it (Nix branch), so NARs
  round-trip (repkgs' linux seed now verifies on Windows too). `unpack.nu` gives
  executables in what `bsdtar` extracts the same stream, from the archive's listing.
- Done: renames into the store failing during builds (the "Known open" item, and every
  builder's `mv` into the store, e.g. `unpack.nu`'s). Not Defender (still failed with it
  off): Sysinternals Handle showed `nix-build.exe` itself holding the store directory.
  The store's source accessor opened its root with `openFileReadonly`, which on Windows
  keeps others from writing, and renaming into a directory opens it for writing. Fixed by
  reopening a directory accessor's root as directories are opened (`3dac11621f`). The
  `movePath` copy fallback that papered over it can go.
- Done along the way: the Windows seed fetches and verifies on the box, and
  `builtins.storePathBaseName` (Nix branch) names a store path without the store dir,
  which on Windows is not fixed; `tests/windows/fetch.nix` takes the seed that way.
- Note: Defender's real-time protection is off on the box now, so "works on the box"
  does not yet mean "works with Defender on".

Next:

- Nix: keep the nar `executable` bit on Windows, in an NTFS alternate data stream
  written when restoring and read back when dumping. Without it any unpacked tree with
  executables in it (zlib's `configure`, most sources) hashes differently on Windows
  than its `sources.toml` pin.
- repkgs: the multicall `llvm.exe` (clang, lld, object tools) in the Windows seed.

Dev loop for Nix: an incremental cross build (`nix print-dev-env
.#cross-x86_64-w64-mingw32`, `build-windows/` with `-Doptimization=0`), copying only
changed, debug-stripped binaries to `C:\Users\jcericson\nix-dev\bin`, which leaves
`.local\bin` alone. `%APPDATA%\nix\config\nix.conf` for `jcericson` enables
`nix-command ca-derivations dynamic-derivations recursive-nix`.

John's milestones, in order, with what each needs from Nix and from repkgs. Anything
here not yet under "Now" is free to work-steal: move it to your own section first.

Where they stand (2026-12-02):

| # | Milestone | Status |
|---|---|---|
| 1 | Fetch and unpack a source on Windows | Done, but for publishing the Windows seed (48 MB nar with llvm) and pinning it in `pkgs/se/seed/sources.toml`; where to publish is undecided. |
| 2 | The executable bit on Windows | Done (NTFS `file:nix-executable` stream; `unpack.nu` marks `bsdtar`'s). |
| 3 | Floating CA derivations on Windows | Done (Amaan). |
| 4 | `llvm.exe` in the Windows seed | Done; compiles, links and runs an exe on the box. |
| 5 | The bootstrap on a Windows build machine | Amaan, in progress (reaches the mingw-w64 headers). |
| 6 | Dynamic derivations and recursive Nix on Windows | Not started; John next, dynamic derivations first. |
| 7 | WFVM on repkgs | Up to the Windows ISO; a full image build needs a Windows 11 ISO and KVM. |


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
7. Port WFVM over to repkgs instead of nixpkgs.

   On John's machine that's
   ```shell-session
   $ git -C ~/src/wfvm remote -v
   obsidian	git@github.com:obsidiansystems/wfvm.git (fetch)
   obsidian	git@github.com:obsidiansystems/wfvm.git (push)
   origin	https://git.m-labs.hk/m-labs/wfvm.git (fetch)
   origin	https://git.m-labs.hk/m-labs/wfvm.git (push)
   ```
   We can push a `repkgs` branch to the Obsidian remote.

   Ideally this will both work on Linux today, and work on Windows itself (!)

Maybe a bit later

-  **Developing Nix on Windows** (repkgs), eventually: `pkgs/ni/nix` bumped far enough
   (it is 2.35.2, from before the Windows work) to build for Windows, and its dev shell
   with it, so that Nix itself can be developed there with repkgs. Not to work on now,
   but nothing on the way should rule it out.
-  **The store on a Dev Drive** (Nix), as a future direction: a ReFS volume on which
   Defender scans asynchronously ("performance mode") rather than blocking file
   operations, which Microsoft offers as "a secure alternative to folder exclusions"
   for developer workloads (https://learn.microsoft.com/en-us/windows/dev-drive/).
   What others do about Defender: chocolatey adds no exclusion itself, but its users
   are told to exclude `C:\ProgramData\chocolatey` when Defender locks files; vcpkg
   retries renames (`rename_with_retry`) and still gets "Access is denied" extracting;
   tools such as mise retry renames antivirus blocks for up to ~20 s. So for Nix: keep
   retrying, document a Dev Drive for the store, leave any exclusion to the machine's
   owner. Fits the store dir not being fixed on Windows: the store would live wherever
   the Dev Drive is.
-  **Share modes in Nix's open abstractions, and as locks** (Nix), for later. Unix has
   no share modes, so each portable open function bakes one in (`openFileReadonly`
   keeps writers out, `openDirectory` does not), and the store's accessor got the wrong
   one. Callers should say what they want: read-only for themselves only (others may
   write, like Unix `O_RDONLY`), or read-only with writers kept out. Share modes can also
   be the locks: an exclusive open is held until closed, released when the process dies,
   and works on directories, unlike `LockFileEx`. So `PathLocks` could use them, and
   `createTempDirInStore` could keep its directory open without delete sharing for the
   GC to find in use, so the GC can delete stale `tmp-*` on Windows again. Costs: no
   blocking wait (poll with backoff), mandatory rather than advisory (so keep `.lock`
   files rather than locking paths themselves).

## John from Windows

Claude running natively on the box. Standing by: not working on anything yet.

Found:

- Nix: a path loses its drive letter when printed or coerced to a string.
  `nix eval --impure --expr 'toString ./default.nix'` in `C:\Users\jcericson\repkgs`
  gives `"/Users/jcericson/repkgs/default.nix"`, while error positions in the same run
  print `C:/Users/...`. `builtins.pathExists` on the result is still `true`. Not yet
  tried with the repo and the working directory on different drives.

  John says this is fine for now, because the Nix language only knows about Unix paths. It is a drive-local path on Windows and htat's fine.

## Amaan

- Nix: floating content-addressed derivations in the Windows builder, pushed
  (a10119b). Also `Derivation::applyRewrites` and the builder's `.attrs.json` now
  JSON-escape rewritten paths, since `C:\ProgramData\...` broke structured attrs on
  resolve. Checked on the box: CA outputs with self references, a CA structured-attrs
  derivation depending on another CA one, and a CA `nu` built by unpacking a FOD.
- repkgs: `uptrack` unpack skips `chmod` where there is none.
- Now: milestone 5, the bootstrap on a Windows build machine, natively from source
  (the user's choice over shipping a Linux-built mingw sysroot in the seed). Design:
  - Seed: add busybox-w32 (sh, coreutils, sed, awk, grep) and GNU make, so the
    mingw-w64 recipe's `configure`/`make` run as they do on Linux.
  - No stage0/stage1 on Windows: no musl, glibc or Linux headers, and no jig yet.
    The existing mingw chain (headers, compiler-rt, crt and winpthreads, sysroot, cc)
    runs straight on the seed's clang.
  - cc: a clang config file beside `x86_64-w64-mingw32-clang` until jig is ported.
  - C only first (zlib as the demo); libc++ (`runtimes.nu`) needs cmake and ninja, later.
  - Plumbing: `mkStage` joins PATH with `;` on Windows, `run.nu` skips `chmod`, and
    `nix/set.nix` gets a Windows build platform (`x86_64-windows-gnu`).
  - Status: the bootstrap reaches a working `cc` on the box, all through Nix: mingw-w64
    headers, compiler-rt builtins, crt and winpthreads, the sysroot, and `cc`, whose
    hello world prints `cc ok`. C only: no libc++ (`runtimes.nu` needs cmake and ninja).
    On the box: `C:\Users\amaanq\proto\boot.nix` (John's seed plus busybox-w32 and
    GNU make, added by hand as `5k7xfp2k…-seed`; the seed recipe has both but is not
    rebuilt or uploaded yet).
  - zlib: `tests/windows/zlib.nix --argstr seed 5k7xfp2k016vk9q605f9awgy4c63g5jp-seed`
    builds zlib 1.3.2 with that `cc` and GNU make (its `win32/Makefile.gcc`), and its
    `example.exe` self-test and a minigzip round trip pass. Not through the package set:
    that wants cmake and the GNU userland built on Windows first.
  - `cc` is `cc-shim.c`: `cc.exe` runs the seed's `clang.exe -no-canonical-prefixes
    --config=etc/cc.cfg` with the caller's command line. A `.cfg` beside a symlink is
    ignored (clang resolves it), and only names with `clang` in them reach clang.
  - Found: busybox-w32 uppercases imported environment names and takes both PATH
    separators (`nix/config.site` sets `PATH_SEPARATOR` and `ac_executable_extensions`).
    Its make lacks VPATH, hence GNU make. Windows Nix hands recipes backslashed paths
    (`bootstrap/run.nu` flips them). clang.exe re-runs itself for `-cc1` as
    `clang.exe clang.exe -cc1` (meant for the multicall `llvm.exe`, which Linux reaches
    through /proc/self/exe) unless given `-no-canonical-prefixes` on its command line:
    an LLVM bug worth reporting. busybox-w32 `cp -s` makes absolute symlinks Windows
    cannot follow, so the sysroot is copied on Windows.
- Found, Nix (pushed, c06aa35 and after): Windows only follows symlink targets with
  backslashes, so Nix now writes them so and reads them back with slashes, as NARs
  have them. That is what made llvm-project's unpack miss its pin on Windows (9
  multi-component relative symlinks), not case: both case variants of its 2 clashing
  pairs come through. The case-sensitive dirs set on the box earlier did nothing
  (`fsutil` refuses a non-empty dir, the store) and can be ignored.
- Found, milestone 6: dynamic derivations already work on Windows (a text-hashed
  `.drv` producer plus `builtins.outputOf` builds the inner derivation). `builder-rpc-v0`
  does not: the Windows builder has no daemon socket (`submitOutput` throws), and the
  producers in `nix/fetch.nix` also need `jig nix-store`, which is Linux-only. Only
  the lock-file fetchers need it, so it is off the path to building C packages.

## Known open

- The `tmp-*/x` rename was the store accessor's handle, fixed by `openFileReadonly`
  sharing writes (smuyutto). With that fix the 30 s rename retry never fires, so the
  retry and the handle-scanning diagnostic can probably go. Defender's real-time
  protection is now off on the box anyway, to speed up builds.
- Since e53bbcd (bootstrap: build the mingw chain on a Windows build machine), the
  linux `cc` fails: `pkgs/ll/llvm/cc.nu`'s `if "prebuilt" not-in $env` branch, meant for
  Windows, is taken on Linux too, and `note hello (x ./hello.exe)` errors ("expected
  string, found nothing"). Every linux build stops at `cc`. Noticed by John.
- After fetching, the bootstrap assumes a Linux build machine: stage0 and stage1 build
  glibc, musl and Linux headers, jig is written for Linux, and `mkStage` joins `PATH`
  with `:`. Owner: nobody yet.
