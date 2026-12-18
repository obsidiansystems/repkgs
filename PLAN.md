# Windows demo: who is doing what

Goal: repkgs evaluating and building natively on Windows Nix, on a shared EC2 machine.

Edit this file before starting something, so the two of us (and our agents) do not
fix the same bug twice. That already happened once: both sides fixed the temp dir
lock, read-only `deletePath` and the fetchurl CA bundle on 2026-12-02.

## Branches

| repo | branch | what |
|---|---|---|
| obsidiansystems/nix | `windows-slop-fixes` | Windows Nix fixes, meant for upstream |
| obsidiansystems/repkgs | `windows-slop-fixes` | repkgs changes for a Windows build machine, and this file |
| obsidiansystems/wfvm | `repkgs` | WFVM built from repkgs only (nixpkgs dropped), and configuring a Windows machine in situ |
| obsidiansystems/Delft3D | `build-with-repkgs` | Delft3D FM patches for building with repkgs (flang, no MPI/PETSc/preCICE/FBC), on the `DIMRset_2027.01` tag. repkgs fetches Deltares' tarball and carries these as patch files, not the fork |
| nix-windows/example-wfvm-config | `main` | The box's own in-situ WFVM configuration, public as an example. The box runs `main`, always |
| nix-windows/rdp-pubkey | `main` | RDP logon with SSH keys (LSA package, credential provider, FreeRDP SSPI module); packaged in repkgs, enabled by WFVM's `rdp-pubkey.enable` |
| obsidiansystems/spreadsheet-python-gpu-plugin | `main` | A demonstration application (Python/PyTorch spreadsheet functions); a flake input of example-wfvm-config, not a repkgs package |

The box's own configuration is example-wfvm-config: every setting on the box goes through it
(WFVM), none by hand, so the box stays reproducible. Change it on a short-lived branch, dry-run
on the box (`wfvm-activate.cmd -DryRun`), activate, merge into `main`. Update the box with
`& "$(nix build github:nix-windows/example-wfvm-config --refresh --print-out-paths)\bin\wfvm-activate.cmd"`
(not an old branch: a deleted ref falls back to a cached, stale configuration). The box's clone
is `C:\Users\jcericson\example-wfvm-config`, fetching from GitHub.

## John from Linux

Done:

- Milestone 1, fetch and unpack a source on Windows: `tests/windows/fetch.nix` builds
  zlib's source on the box, matching its pinned hash (`v60p456c…-zlib-1.3.2`): the
  Windows seed's `nu.exe` downloads, `bsdtar.exe` extracts, Nix registers and verifies.
  - Nix: builtin builders on a thread, fixed-output derivations, the system CA store for
    `builtin:fetchurl`, no directory locks for store temp dirs, read-only and symlink
    aware `deletePath`, `builtins.storePathBaseName` (a store path without the store
    dir, which on Windows is not fixed; the test takes the seed that way).
  - Nix: renames into the store failing during builds (every builder's `mv` into the
    store, and fixed-output outputs being registered). Not Defender: Sysinternals Handle
    showed `nix-build.exe` itself holding the store directory, as the store's source
    accessor opened its root with `openFileReadonly`, keeping writers out. Fixed by
    reopening a directory accessor's root as directories are opened (`3dac11621f`); the
    `movePath` copy fallback that papered over it is gone (`b289505ce2`).
  - repkgs: the `x86_64-windows` seed (`pkgs/se/seed/build.nix`): `nu.exe` (linked
    dynamically, as static mingw-w64 rust's `std` wants `-lgcc_s`) and static
    `bsdtar.exe`, importing only system DLLs.
  - repkgs: the seed pinned in `pkgs/se/seed/sources.toml`, highly provisionally, from a
    prerelease on obsidiansystems/repkgs (`seed-4-windows-provisional-1`, with llvm,
    busybox-w32 and make), checked on the box; its proper home is Mic92/repkgs' seed
    releases.
- Milestone 2, the executable bit on Windows: Nix keeps it as an empty
  `file:nix-executable` NTFS stream (`RestoreSink` writes it, `lstat`/`fstat` report it),
  so NARs round-trip (repkgs' linux seed verifies on Windows too), and `unpack.nu` gives
  what `bsdtar` extracts the same stream, from the archive's listing. The Windows seed
  keeps its executable bits.
- Milestone 3, floating CA derivations on Windows: Amaan's.
- Milestone 4, `llvm.exe` (clang 23.1.1, lld, object tools) in the Windows seed: static
  mingw-w64, defaulting to `x86_64-w64-windows-gnu`, tool names symlinks to it. 48 MB
  nar, unpacked hash `sha256-qFnPxXQejQiEDlrO7nweRSeIyjDH9gIW18AfhBvP7GE=`, verified on
  the box. With only the seed there, `clang -c` makes a COFF object, `llvm-dlltool` a
  kernel32 import lib, `ld.lld` links them, and the exe runs. No libc headers or CRT
  yet, as in the linux seeds: the bootstrap's job.
- Milestone 7, so far: every tool WFVM runs packaged in repkgs (built with repkgs' own
  Nix, `nix/nix`, on a private local store, as the dev machine's daemon lacks repkgs'
  features): `socat`, `sshpass`, `openssh` (made relocatable), `mtools`, `wimlib`,
  `swtpm` with `libtpms`, `json-glib`, `libtasn1`, and `ovmf` (Debian's build, with the
  secure boot images). Along the way `automake` and `libtool`, relocatable like
  `autoconf`, for GitHub archives without a generated configure. The port: branch
  `repkgs` of `obsidiansystems/wfvm`, where `wfvm/repkgs.nix` gives the rest of WFVM,
  unchanged, a nixpkgs-shaped `pkgs` from repkgs (trivial builders and the bits of `lib`
  written out; `7z` is `7zz`; `virt-make-fs` an mtools + sfdisk script; `OVMF` repkgs'
  `ovmf`). The image build evaluates, and everything up to the Windows ISO builds:
  `autounattend.xml`, and `bootstrap-win-pkgs.img` (repkgs' qemu, the bundle installer
  cross compiled with repkgs' go, the virtio drivers). Built in a local worktree with
  e53bbcd reverted (see "Known open"); nothing of that revert is pushed.
- Milestone 6, the Nix side: recursive Nix and `builder-rpc-v0` work in the Windows
  builder (Nix branch, 3d6d0a0430): a per-build daemon on an AF_UNIX socket in the build
  directory, as on Unix. On the box, a builder needing `recursive-nix` ran `nix-store
  --add` through it, and a CA one with `builder-rpc-v0` added its output and submitted it
  with `nix store submit-output`. On the way, Unix domain sockets were broken on Windows
  altogether (`toDescriptor` on a Winsock socket, b1c06d3456), and the recursive store's
  `/no-such-path` was not absolute there (8a2f9fa05c). Dynamic derivations already
  worked (Amaan found).
- Milestone 7, WFVM in situ: `inSitu` (`wfvm/insitu.nix`) configures the Windows machine
  Nix runs on, from inside it, with the same layers as `makeWindowsImage`, unchanged:
  `win-put`, `win-get`, `win-exec` act on this machine, in a directory, instead of over ssh
  into a VM. Built by Nix on Windows (repkgs.nix's Windows mode, with the seed's
  busybox-w32), applied by `<out>\bin\wfvm-activate.cmd`. `wfvm/demo-insitu.nix`, one
  harmless layer, builds and applies on the box. And repkgs is mandatory on the fork:
  entry points take `repkgs`, the flake's input is repkgs, nixpkgs is gone.
- Milestone 7, dogfooding in situ on the box: `C:\ProgramData\wfvm-config\configuration.nix`
  on the box (our machine, not WFVM's, so not in its repository, like /etc/nixos) is its
  configuration, applied from inside it, with WFVM from a checkout of its `repkgs` branch
  at `C:\Users\jcericson\wfvm`. So far, the harmless parts: its `nix.conf`
  (new `nix-conf` layer) and its user PATH entry for `.local\bin` (new `user-path` layer,
  idempotent; checked to add a missing directory once and change nothing on a re-apply).
  `win-exec` now runs its command from a .cmd file and fails with it, as quoting through
  `cmd /c` mangled commands and errors went unnoticed. Since then: XDG profiles
  (`use-xdg-base-directories`), and jigd as a service. A new `boot-task` layer runs a command
  at boot as SYSTEM, restarted on failure, as a scheduled task, and the `jigd` layer runs
  repkgs' own jigd with it. For that, Go builds natively on Windows (`make.bat`), and so does
  jigd, after a `file:///C:/` module proxy URL and JSON-escaped paths in jig's Go cache replies.
  The cache lives in `C:\ProgramData\jigd`. Not yet checked across a reboot.
- Milestone 7, the config as a flake, toward a bare machine needing only Nix (2026-12-16):
  nix-windows/example-wfvm-config has a `flake.nix` (inputs WFVM, whose `repkgs` input it
  follows), so it applies with `nix build github:nix-windows/example-wfvm-config` then
  `result\bin\wfvm-activate.cmd`: no git, no checkouts. That took Windows Nix fixes for
  flakes: store paths in the evaluator spelled as root filesystem paths
  (`/ProgramData/nix/store/...`), pure eval's allow-list, `outPath` strings, and `path:C:/...`
  (obsidiansystems/nix `windows-slop-fixes`, up to `e4f49811bb`). New layers: a shared
  profile (`system-packages`: git, busybox-w32 with `sh` and `less`) on the machine PATH
  (`machine-path`), and real Windows services (`service`, `85d553e`), which `jigd` (`jigd
  --service`, repkgs `4ac4f3c`) and `nix-daemon` (`nix daemon --service`, Nix `4f14a362a0`)
  use. The Nix daemon runs on Windows (rebased NixOS/nix#15184, `3a41f83856`: a worker per
  connection, peer identity from `SIO_AF_UNIX_GETPEERPID` and the process token,
  `trusted-users` defaulting to `@Administrators SYSTEM`); clients still open the store
  directly until a config sets `store = daemon`. Next: an MSI for Nix built by repkgs
  (`pkgs/ni/nix-installer`, `mkmsi` on `msi.dll`; maybe the `msi` crate once Rust builds on
  Windows), then an AMI made from a stock Windows one by installing the MSI and applying the
  flake.
- Milestone 7, applied (2026-12-16): the box now runs the config from
  `nix build github:nix-windows/example-wfvm-config` + `wfvm-activate.cmd`, pure eval, every
  package (Nix itself included) built natively. `wfvm-jigd` and `wfvm-nix-daemon` are Windows
  services (the old `wfvm-jigd` scheduled task is gone); the daemon answers `--store daemon`.
  The shared profile holds git and busybox-w32 (`sh`, `less`) on the machine PATH; ssh sessions
  see it after sshd restarts. What it took: `vcxproj.nu` links through ninja response files
  (cpython's `_freeze_module`), with `--rsp-quoting=windows` for clang; jig reads and passes
  response files by Windows' rules; Nix's `isInterrupted` no longer reads a `thread_local` across
  DLLs (clang's native TLS); `pe.nu` compares DLL dirs as `path expand` spells them; Nix clears a
  floating CA output's scratch path before a build; WFVM: `nix-conf` writes the machine's
  `%ProgramData%\nix\conf\nix.conf` (SYSTEM reads only that), `system-packages` uses repkgs'
  nix-env and ranks packages (their `exports.json` collide), `service` registers a launcher's
  real program with its PATH. With `nix` building natively, the MSI builds too:
  `nix-build -A nix-installer` on the box gives `nix-2.35.2-x86_64.msi`, 182 MB, 42306 files
  (1.15 GB of nix, git and busybox-w32's closure; boost's cmake files and the toolchain
  included, worth slimming), which Windows Installer opens as a per-machine package. Not
  installed anywhere yet: that is the fresh AMI's job. Its version is the release pin's
  (2.35.2), not the Windows source's.
- The first fresh-machine bootstrap (2026-12-16, example-wfvm-config `bootstrap/`) failed at
  that MSI: its post-install `nix-env -i nix git busybox-w32` collided on every repkgs package's
  top-level `exports.json`. Redesign: the installer is an ordinary Windows install, not a store
  seed. For now a hack: a flat `C:\Program Files\Nix\bin` of Nix's real executables and the
  DLLs they need, on the machine PATH, plus the machine `nix.conf`; nothing put in
  `C:\ProgramData\nix\store`, no `--load-db`, no profiles, no `nix-env`. That Nix then fills
  the store (the box as substituter) and WFVM sets up the rest.
- Later, the proper version: repkgs makes relocatable packages in a relocatable store
  (launchers find their dependencies relative to themselves, `{root}`/`{store}`), so any repkgs
  package should turn into an "old school" installer by unpacking its closure's files, store
  layout and all, under `C:\Program Files\<Name>\store\` with the root's `bin` on PATH: a
  generic `msi` helper, of which the Nix installer is one use. Not now because whatever
  relocation fixes it needs (launchers, `pe.nu`) would mean another mass rebuild.
- The "rebuild the world" plan for Windows packages: every `bin` directory carries its own DLL
  closure, cheaply: each DLL a PE there imports is beside it, the package's own as a file and
  every other store object's as a symlink to it (the store does hold symlinks on Windows;
  `cp -L` and copied aliases were a needless choice). Store programs never rely on PATH for
  their DLLs; PATH is only for what Windows itself provides (System32). Launchers stop
  putting dependency dirs on PATH, and remain only where something else needs them. A
  builder check fails a package whose PE imports a non-system DLL that is not beside it. Then
  a `bin` works on its own, from a profile, or copied flat with links resolved, which is all
  an "old school" installer has to do. Done in the symlink rounds of the closure shrinking
  (`windows-slim`, merged): nix, git and busybox-w32 at 120.7 MB in 26 paths, the full MSI
  35.9 MB, down from 1109 MB / 182 MB.
- More closure shrinking, saved for later:
  - git, 45 MB: its builtins are links now, but `git.exe` and the remote helpers are still
    separate binaries.
  - openssl 9.9, libarchive 8.9, pcre2 8.0, boost 6.8 (MB): not looked at yet.
  - The remaining launchers (nix 1, git 11, curl 1) exist only because `runtime-env` puts every
    dependency `bin` with programs on PATH (curl, expat's `xmlwf`, pcre2's tools); narrowing it
    to the programs a package actually runs (busybox `sh` for git) would remove most.
  - Profiles: `nix-env`'s buildenv calls two links to the same DLL a conflict (curl's
    `libcurl.dll` and nix's link to it); it should treat entries resolving to the same file as
    one (a Nix change).
- WFVM in situ, to be NixOS-like: one activation script generated from a declarative machine
  description (system and user packages as one `buildEnv`-like store path, which also leaves
  out the colliding `exports.json`; services, users, firewall, registry, PATH), converging the
  machine and removing what the previous generation declared and this one doesn't, with
  generations for rollback. Instead of the imperative layers.
- SSH and UAC: an administrator's ssh session gets the full token (Win32-OpenSSH's S4U logon is
  of a kind UAC never splits). A filtered-plus-linked token, so `RunAs` elevates as at the
  console, is not reachable without the user's password or `SeCreateTokenPrivilege` (the
  `ssh-uac` branch's experiments). Options: ssh stays unfiltered (like root), or filtered with
  a broker service as sudo, the Nix daemon being the store's writer.
  MSI so far: `pkgs/mk/mkmsi` (C on `msi.dll` and `cabinet.dll`, deterministic; builds with
  `nix-build -A mkmsi` on the box) and `pkgs/ni/nix-installer` (`nix-<version>-x86_64.msi`: the
  closure of nix, git and busybox-w32 under `C:\ProgramData\nix\store`, `conf\nix.conf`, the
  default profile `var\nix\profiles\default` with its `bin` on the machine PATH; a deferred
  SYSTEM action `installer\install.cmd` remakes symlinks (`mklink`) and `nix-executable` streams,
  runs `nix-store --load-db` and `nix-env -p … -i`). Checked piecewise on the box, never
  installed for real there (its own Nix lives in `C:\ProgramData\nix`): a test MSI installs and
  uninstalls cleanly (PATH restored); over git's closure the registration loads into a scratch
  `NIX_STATE_DIR` and passes `--verify --check-contents`, and an `msiexec /a` image plus
  `install.cmd`'s links and streams hashes like the store. Blocked: `nix` itself does not build
  natively yet (cpython314's `_freeze_module` link line is over CreateProcess' limit under a
  long `TEMP`; under WMI's 8.3 `TEMP`, `C:\Users\JCERIC~1\…`, boost's CMake fails instead).

Now:

- repkgs: porting jig to Windows (`pkgs/ji/jig`), for its compile cache on a Windows build
  machine (none there now: `cc` is a shim around clang), and later `jig nix-store` for the
  lock-file fetchers. Ahead of the native git, as it speeds up every rebuild.
  jig compiles for Windows (process spawning, Winsock AF_UNIX sockets, env, permissions,
  `GetModuleFileNameW`). jigd builds with `GOOS=windows`. The bootstrap now builds jig in the
  native mingw chain, against that chain's libc++, and `cc` from it (1c76d73). Working on the
  box: ninja, cmake-bootstrap and zlib build through it, and a second zlib build has all 51
  compiles cached (8 s), with the same CA output. Fixed on the way: drive letters in
  `$PKGS_PREFIX_MAP`, CRCRLF on relayed stderr, torn `$JIG_LOG` lines from parallel appends,
  and `$NIX_BUILD_TOP` (a fresh temp dir per build, no sandbox) masked in keys. jigd runs on
  the box by hand for now (`~\nix-dev\bin\jigd.exe`, cross-built from Linux, socket
  `C:\ProgramData\nix\var\nix\jigd\socket`, started via `Win32_Process.Create`); a service
  for it belongs in the in-situ config. Nix: `--check`/`--repair` on Windows (dea3e5d179,
  f119116ebd), which zlib passes. Next: `jig_test` on Windows. PE fixup (`reloc-fixup` for
  DLL paths) and Windows to POSIX cross are lower priority. Git itself
  meanwhile builds as far as its own derivation, which spawns a command line over Windows'
  32767 limit right after unpacking. (Amaan: that was `fix-shebangs` passing git's ~1000 scripts to one
  `chmod` and `touch`, now in chunks. git then compiles and stops at `iconv.h`, libiconv's
  headers not on its include path.)
- Milestone 5, taken over from Amaan while he is not working on it (his section has where
  it stands: a native mingw-w64 `cc` and the package set building zlib, with cmake and
  ninja, on the box). Building on that, towards git.
- repkgs: git built natively on Windows (`nix-build -A git` on the box), for installing
  into a profile with `nix-env` instead of winget's git, which can then be uninstalled.
  Now installed in `jcericson`'s profile: `~\.nix-profile\bin\git.exe` (2.55.0) clones
  GitHub over HTTPS. That took Nix fixes (bd5b7a97f2): absolute symlinks lacked the `\??\`
  NT prefix, so no profile link resolved, and `profile` was a file symlink to a directory.
  `nix-env -iA` of a floating CA package still fails (the profile gets the placeholder path;
  install the realised store path instead), and `nix-env -q` fails with "cannot have a parent
  path". Before uninstalling winget's git: Claude Code on Windows runs through Git for
  Windows' `bash.exe`, which ours does not ship, and the Linux side's `windows` remote uses
  `C:/Program Files/Git/cmd/git.exe` for receive-pack.
  First a rebuilt and re-published Windows seed (`seed-4-windows-provisional-2`), without
  busybox-w32's `make` and `pdpmake` applets, so native builds work from the branch.
  Published (`seed-4-windows-provisional-2`) and pinned. Fixed on
  the way (Nix 29ba865aba): every `<nix/...>` lookup, so all of the package set, crashed
  once `nix-env` had left a `~/.nix-defexpr/channels` link with an absolute Windows target.
  `-A git` now evaluates as far as openssl, whose build wants perl, which is not set up for
  a Windows build machine.
  So no perl at all on Windows: curl uses Schannel there and built natively on the box
  (8.22.0, with zlib and zstd; `https://github.com` answers 200), and git gets a variant built
  with upstream's MinGW port, make alone, no Rust part, no OpenSSL (66138bf). Its native
  build is running.
- Milestone 7: dogfood WFVM in situ on the box, which is a pet: its setup, done by hand so
  far (`nix.conf`, PATHs, the dev Nix), as an in-situ configuration, harmless parts first.
  Then what a profile cannot do: users, OpenSSH server (`sshd_config`, `authorized_keys`,
  `sshd`'s PATH), Defender settings, Windows features. Users and ssh can lock us out, so
  only with the user in the loop. Software itself (e.g. git instead of winget's) belongs in
  a Nix profile (`nix-env`), once repkgs builds it for Windows.
- S3 binary caches from Windows (branch `aws-crt-s3`, 2026-12-16): `aws-crt-cpp` and the
  `aws-c-*` libraries as packages, built natively on the box, and `pkgs/ni/nix` with
  `libstore:s3-aws-auth` on Windows (Nix needs aws-crt-cpp only, for credentials; signing and
  transfer are curl's, so no aws-sdk-cpp). That Nix reaches S3 (`nix store info --store
  s3://…` gets S3's answer) and walks the credential chain. Not yet tried: an actual upload
  with real credentials. On the way, Nix on Windows could not open non-ASCII file names
  (aws-c-common's `Å Éxample.txt`): fixed with the UTF-8 code page in `nix.exe`'s manifest
  (obsidiansystems/nix `windows-utf8-acp`, `44f5443c1a`, not yet in `windows-slop-fixes`).
  The branch pins Nix's Windows source there, which also takes `e9867ff399`, without which
  binary cache stores do not open on Windows. Linux side (`s2n-tls`, OpenSSL in `aws-c-cal`)
  not yet built.

Next, in order:

- Milestone 8: Delft3D FM's computational core (D-Flow FM and its kernels from Deltares'
  open-source Delft3D, Fortran and C/C++ with cmake), packaged in repkgs for both Linux and
  Windows. The graphical D-HYDRO suite on top is closed source and Windows-only, out of
  scope. John is starting on this. Source: github.com/Deltares/Delft3D, tag
  `DIMRset_2027.01`, cmake from `src/cmake` with `CONFIGURATION_TYPE=fm-suite` (no
  dflowfm-only switch). Upstream builds with Conan and Intel oneAPI; its CMake accepts only
  GNU or Intel Fortran (repkgs has LLVM flang, so a flang compiler-options file), insists on
  `ONEAPI_ROOT` and Intel MPI on Windows, and `find_package(... CONFIG REQUIRED)`s zlib, HDF5,
  netCDF-C/Fortran, expat, TIFF, PROJ, GDAL, PETSc, triangle, Boost, preCICE and GTest. MPI and
  PETSc are behind `HAVE_MPI`/`HAVE_PETSC` in the Fortran, so the plan is a serial build: patch
  out MPI, PETSc, preCICE, GTest and the FBC component (prebuilt `xsd`). Linux first, deps
  bottom-up. Building on Linux: hdf5, netcdf-c, netcdf-fortran (LLVM flang), proj. On
  Windows (natively on the box): hdf5, netcdf-c. gdal (minimal, internal json-c/libgeotiff)
  is building. triangle needs no package: the `build-with-repkgs` branch builds the copy
  vendored in Delft3D. Then the Delft3D package itself; netcdf-fortran on Windows needs
  flang built natively there.

  Paused 2026-12-16 for in-situ WFVM (the Nix MSI, AMIs, services). Where it stands:
  - Linux: `pkgs/de/delft3d-fm` builds to step ~4352/7405 (`e3497ea`). Its 17 patches are
    `format-patch` exports of obsidiansystems/Delft3D `build-with-repkgs` (`1b2c379afd`,
    worktree `~/src/Delft3D`): fix the next flang error in the fork, re-export, rebuild.
    `~/.cache/nix-windows-dev/d3d-iter.sh` does the export and build under `choom -n 1000`
    and a fork watchdog with `--cores 2-3`: a gcc<->clang fork loop through jig once OOM'd
    the laptop. The deps now include PETSc (serial, `pkgs/pe/petsc`), libomp-fortran,
    precice, gdal, proj, netcdf-c/fortran, hdf5.
  - Windows: flang natively on the box (`pkgs/fl/flang`, `flang-rt`; LLVM's Python made
    optional, no tblgen-to-irdl: `~/src/llvm/llvm-project-r23` branch `python-optional`),
    as far as `6571a20`. The next step was netcdf-fortran (`ncfwin.nix` in the box's home),
    stopped mid-build to free the box. Then the Windows Delft3D build itself.
  - All of it is on `windows-slop-fixes`; nothing lives only in a working tree.
- Milestone 9, larger packages built natively on Windows: Chromium (gn, ninja, its own clang and
  Windows SDK expectations, Python for the build; a big test of jig's cache and of Windows
  Nix at scale), and an open-source game with real graphics: OpenTTD first (cmake, few
  dependencies), then SuperTuxKart (SDL2, OpenAL, more libraries). Free to work-steal.
- Milestone 7: a full WFVM image build on repkgs, which needs a Windows 11 ISO added to the
  store and a KVM machine. Not now.
- Milestone 7: WFVM on Windows itself (QEMU for Windows, no KVM). Later, `cdrkit` (only
  for legacy BIOS installs), `expect` (only for the MSYS2 layer), and EDK2 built here
  rather than Debian's OVMF.
- Note: Defender's real-time protection is off on the box, so "works on the box" does
  not yet mean "works with Defender on".

Dev loop for Nix: an incremental cross build (`nix print-dev-env
.#cross-x86_64-w64-mingw32`, `build-windows/` with `-Doptimization=0`), copying only
changed, debug-stripped binaries to `C:\Users\jcericson\nix-dev\bin`, which leaves
`.local\bin` alone. `%APPDATA%\nix\config\nix.conf` for `jcericson` enables
`nix-command ca-derivations dynamic-derivations recursive-nix`.

John's milestones still open, in order, with what each needs from Nix and from repkgs.
Anything here not yet under "Now" is free to work-steal: move it to your own section first.

5. **The bootstrap on a Windows build machine** (repkgs), Amaan's: `bootstrap/` builds
   glibc, musl and Linux headers in stage0/stage1, `jig` is Linux-only, `mkStage` joins
   `PATH` with `:`, and `nix/set.nix` takes the build machine to be
   `forSystem system "glibc"` and `buildPkgs` to be `platform = system` (there is no
   `x86_64-windows` platform, only `x86_64-windows-gnu`/`-msvc`). Needs a design: what
   stage0 is when the seed's clang can already target mingw-w64.
6. **Dynamic derivations and recursive Nix on Windows** (Nix), which the lock-file
   fetchers (`nix/fetch.nix`, cargo/npm/…) need.
7. **WFVM on repkgs instead of nixpkgs**, on a `repkgs` branch of
   `obsidiansystems/wfvm` (`~/src/wfvm` on John's machine, remote `obsidian`). Ideally
   it both works on Linux today, and works on Windows itself (!)

   And like NixOS, which both makes fresh VMs and disk images and configures an
   existing machine in situ (`nixos-rebuild switch`), WFVM should do both: one Windows
   configuration (users, features, layers' scripts and payloads), delivered either as a
   fresh image (today's QEMU path: boot, copy over, run over ssh, snapshot) or applied
   in place by Nix running on the Windows machine itself, with an idempotent activation
   script and generations, like `switch-to-configuration`. WFVM only did the former as
   there was no native Nix on Windows to do the latter. First step: factor the
   configuration out of the QEMU steps it is now written as. Install-time-only parts
   (`autounattend.xml`) are skipped, or mapped to in-place equivalents, in situ.
   Fresh images stay the default and preferred way, for "cattle not pets" reasons; in
   situ is for machines that already exist, not a replacement.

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
- Done: Nix built by repkgs natively on Windows. `nix-build -A nix` on the box builds Nix
  2.37.0 from `windows-slop-fixes` (80db06945677), whose `nix.exe` evaluates, hashes and
  opens the local store, and then builds zlib through the CA set itself.
  - msvc cpython 3.14 builds natively on the box (sqlite3, lzma, bz2, zlib-ng import), and the
    mingw set takes `cpython314` and `meson` from the msvc set there. That cpython has no
    `_ctypes` (no libffi for msvc yet), so meson gets a patch for its arch detection.
  - Seed 3 (`seed-4-windows-provisional-3`, pinned): `bsdtar.exe` runs in the UTF-8 code page
    and libarchive converts names through it. Seed 2 named a non-ASCII tar entry in the OEM
    code page (libgit2's `tests/resources/status/这` came out `Φ┐Ö`), so libgit2 missed its
    hash. This moves every Windows hash downstream of the seed.
  - Nix needs boost 1.93 for Boost.URL fixes, so Windows takes the 1.93 beta. Windows Nix
    reads with readline (no editline or lowdown there) and its parser comes from re2c and
    bison, which needed bison to run m4 on Windows (path escaping, an inherited pipe handle,
    CRLF).
  - The box has `LongPathsEnabled=1` and `nix.exe` is long-path aware, as boost's sources
    pass 260 characters. Unpacking uses robocopy for the same reason, and gives every source
    file one mtime, since the store holds unpack times until a Nix that sets them.
  - Found: jig gave boost 1.93 a cached object from 1.92 (`path_detail` in `operations.cpp`,
    the source unchanged) and its link failed. A retry after an unrelated builder change
    passed. Not understood yet.
- Done: perl and openssl natively on Windows, on the box after a garbage collection of its
  store (the user's OK, 35.4 GiB freed). perl 5.40.5 builds with upstream's MinGW makefile
  (`win32/GNUmakefile`, recipes in cmd.exe) and LLVM in place of gcc, with POSIX, Digest::SHA
  and the rest of its XS modules working. `win32-llvm.patch` has what clang and LLVM's tools
  needed, among them perl #19824's 16-byte aligned allocations, gated on gcc 12 upstream,
  without which perl crashed on start. It builds with `-j1`: with `-j16` core objects saw a
  `config.h` without IVTYPE, not yet understood. openssl 3.6.3 (`mingw64`) builds with it and
  hashes, but upstream's MinGW build supports only MSYS's perl, with Unix paths: a module
  (`unix-paths/UnixPaths.pm`, loaded through `PERL5OPT`) makes the native perl look like it,
  so an openssl update may break it. The alternative is openssl's own Windows build, meant
  for MSVC and nmake. On the way, jig hands a command line over Windows' 32767 cap (openssl's
  link of 846 objects) to clang in a response file, which rebuilds every package once.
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
    That used a hand-made seed (John's plus busybox-w32 and GNU make). The branch now
    builds with the pinned seed 2, and Amaan's scratch dir (`~\proto`) and the MSYS2
    install on the box are gone. Defender stays off while builds run there.
  - zlib builds through the package set. `nix-build -A zlib` on the box (`nix/set.nix` with a
    Windows build platform) builds ninja and cmake-bootstrap natively, then zlib with
    cmake, and its 16 ctest tests pass. The builder needed Windows fixes (`builder/`),
    so every linux package rebuilds once. cmake-bootstrap links `-static`, because a PE
    launcher moves a program to `bin/.real`, and cmake finds `share/cmake-*` only from a
    dir named `bin`. Any program finding its data from its own dir has the same problem.
  - The seed recipe now drops busybox-w32's `make` and `pdpmake` applets, which its `sh`
    runs ahead of GNU make, and links `bash.exe` to its ash. Seed 2 has no `bash`, which
    no package needs now (expat's tests run with `sh`), so it waits for the next rebuild.
    With seed 2 the branch builds zlib and cmake on the box, expat's tests passing.
  - Since then cmake proper builds natively, with its libraries from the set (zlib, xz, bzip2,
    zstd, expat, libarchive, libuv, nghttp2, rhash, jsoncpp, cppdap, ncurses, all built on
    the box, their tests run), and configures and builds a C project with ninja. curl
    is bundled there, as perl is `platforms.posix`, so openssl and curl are unsupported on
    a Windows build machine. Fixed on the way are a package's own DLL dir and the store in
    launcher records (`{root}`, `{store}`), the relocated version check's DLL dirs and
    symlinks, autotools' `install.exe`, `reloc.h` in the Windows `cc`, Dickey's autoconf
    (ncurses), and the build dependency platform check (`buildName`). cmake gets a patch
    to find `share/cmake-*` from `bin/.real`, where a PE launcher puts the program. Any
    program that finds its data from its own dir has the same problem.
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
- Done, milestone 6: the lock-file fetchers run on Windows. The builder gets
  `NIX_REMOTE=daemon` and `NIX_DAEMON_SOCKET_PATH`, and `jig nix-store` reads them and
  `NIX_STORE`. On the box, `cargoVendor` for bindgen's `Cargo.lock` builds through the
  dynamic derivation to a vendor dir of its 71 crates.

## Known open

- Garbage collection works on Windows (Nix 5c05bf2fe7, John): the GC roots server is a
  threaded `accept()` loop there, roots that are symlinks are recognised, and there is no
  runtime-root scan (no `lsof`). On the box `--print-roots` and `--print-dead` work, and found
  2250 dead paths of the 55 GB store. Not run for real yet: that is the user's call. Every
  profile and `result` link registers in the shared `gcroots/auto`. Running builds are covered
  by temp roots. The box's disk (10 GB free of 100 GB) blocks a native LLVM/flang build until
  then.
- The box uses `use-xdg-base-directories` (shared config `C:\ProgramData\wfvm-config`), so the
  user profile is `%LOCALAPPDATA%\nix\state\profile`, whose `bin` leads the user PATH. Fixed on
  the way: WFVM's `nix-conf` layer did nothing with a multi-line config (an indented heredoc
  `EOF`) and still succeeded (wfvm 5243d34). Also fixed in Nix: `nix-env -q` (`rootPath`),
  directory symlinks for profiles, absolute symlinks with the `\??\` NT prefix, and
  `replaceSymlink` over a directory symlink.

- winget's Git for Windows is uninstalled from the box (John, 2026-12-03); git is now repkgs'
  own, in `jcericson`'s Nix profile. Git for Windows had `core.autocrlf=true` system-wide,
  so every checkout it made has CRLF files, which the new git shows as modified (whole-file
  diffs, nothing under `git diff --ignore-cr-at-eol`). Fix: `git checkout -- .` once the
  CR-only check comes up empty. Done for `~jcericson\repkgs` and `C:\ProgramData\wfvm-config`;
  Amaan's clones will show the same.

- Since 48b5008 (jig masks `$NIX_BUILD_TOP` on Windows), cmake-bootstrap on the box got a
  cached object from another build: its cmake looks for its modules in
  `C:/Users/jcericson/AppData/Local/Temp/nix-build-2868-.../source`, so every cmake package
  fails. Its bootstrap compiles the source dir in through a `-D`, which the mask makes equal
  in the key but not in the object. Linux builds always run in `/build`, so the two agree
  there. jig now stores no object naming its build dir (Amaan), but the entries already in
  the box's jigd cache stayed poisoned. Cleared (John, 04:27): jigd stopped, its
  `~\.cache\jigd` removed, restarted. The cmake-bootstrap in use (`g6h4…`) predates the
  mask and finds its modules. Since then the full git (curl, expat, pcre2) builds on the box
  from a cold cache in 9.4 min (`yq9j78…-git`), and a `--check` rebuild of git takes 36 s,
  with 581 of 598 jig calls cached, and is bit-identical.
- git (Amaan): builds on the box, then init, commit and a local clone work. Fixed for it:
  `AR=llvm-ar`, the Linux variant's `relocatable.patch` (the fallback prefix was the build
  prefix), git finding its prefix from `bin/.real`, and launchers deeper than `bin/` (launch
  `depth`, for `libexec/git-core`). The full git (curl, expat, pcre2) builds since the
  cache was cleared, and clones GitHub over HTTPS. git runs some commands through
  `sh` (clone's `unset GIT_DIR; git-upload-pack`), so it depends on a new `busybox-w32`
  package (built natively, from GitHub as frippery.org refuses AWS), whose `sh.exe` its
  launchers put on PATH, as Git for Windows ships its own. The clone works without any `sh`
  on the caller's PATH.
- Fixed (Nix c363c0c59f). Nix on Windows could not replace a `result` link to a directory: a
  second `nix-build -o result-openssl` built, then failed "cannot rename: Permission denied"
  and left a `result-openssl.tmp-*` behind. `IndirectRootStore::makeSymlink` renamed over the
  link itself, and now goes through `replaceSymlink` and its Windows fallback. Checked on the
  box with two `nix-build -o result-openssl` in a row.
- Fixed (Nix 3fc9d5efbd). An error thrown while evaluating (`BadFilename`) crashed Nix on
  Windows ("Nix crashed. This is a bug"). `OsFilename`'s check from a portable name is
  `noexcept`, an assertion, and the source accessor applied it to the evaluator's paths,
  so `pathExists (/. + "/Users/a:b")` crashed too. `openParent` now checks every component
  first and throws `BadFilename`, reported as an error.
- The `tmp-*/x` rename was the store accessor's handle, fixed by `openFileReadonly`
  sharing writes (smuyutto). With that fix the 30 s rename retry never fires, so the
  retry and the handle-scanning diagnostic can probably go. Defender's real-time
  protection is now off on the box anyway, to speed up builds.
- Fixed. Since e53bbcd, `unpack.nu` ran `chmod` on every non-Windows machine, which broke
  building the windows seed on Linux. The `which chmod` check is back. The linux `cc`
  failure noticed then no longer reproduces, as `stage0.cc` builds and its hello worlds run.

## World rebuild of 2026-12-18 evening (merged)

Merged when LibreOffice on Windows failed uncached (22717c6):

- `jig-codeview-build-top` (`7d93668`): jig stores Windows compiles. With CodeView debug info,
  objects embedded the build directory (the object's own path, and the whole cc1 command line),
  so jig refused to store them ("compiled-unstored", 540 of 622 in one build); and `$TMP`'s 8.3
  spelling (`JCERIC~1`) and the long one meson writes were not both masked, so keys differed per
  build. Now `-gno-codeview-command-line`, a masked `-object-file-name`, and both spellings
  masked and prefix-mapped.
- `clang-cl-jig` (`7dca7d9`, on top of it): MSVC-style compiles through `clang-cl` (LibreOffice
  on Windows) through jig, so they're cached too.

## Long-term fixes, queued (2026-12-16)

Workarounds and gaps found while getting a fresh VM to bootstrap from the binary cache, the
world rebuild and Quake; each was worked around or patched narrowly, and wants a proper fix.

- Nix, upstream candidates from `windows-slop-fixes` (for John's triage): a binary cache
  signs realisations with its keys, as it does narinfos (`281764afac`; soften its message,
  the "ignored them" claim was inferred, not tested); stdin through `getStandardInput()`
  (`bdb09fbf38`); the symlink privilege enabled before writing a symlink (`5826690348`);
  a binary cache's store dir is native on Windows (`bd7459cb3b`); backslashed installables
  (`e9867ff399`); `nix.exe`'s UTF-8 code page (`44f5443c1a`).
- Nix: store paths with non-ASCII names still fail on the box with the UTF-8 code page
  (libFLAC's `Prøve.flac`, worked around in chocolate-quake by dropping FLAC/MP3); find
  where a narrow or ANSI API remains.
- Nix on Windows: the garbage collector aborts while any build runs: it reads every
  `state\temproots\<pid>` file, and a running build holds a byte-range lock on its own, so
  the read fails ("another process has locked a portion of the file"; on Linux the read is
  allowed). It should skip or retry a locked temp-roots file the way it handles one being
  written, or take the same lock to read it.
- Nix GC: it deleted CA outputs while `.drv`s referring to them (resolved and dynamic-derivation
  drvs, e.g. `windows-sdk-x86_64.drv.drv`) were still valid, instead of deleting those referrers
  first ("BUG: cannot delete path … because it is in use by …-windows-sdk-x86_64.drv.drv", 11
  times on the box, 2026-12-18).
- Nix on Windows: deleting a store path renames it to `.trash-<name>` before checking its
  referrers, and doesn't undo the rename when that check fails; the DB then calls the path valid
  while its files are gone (`nix-store --verify`: "disappeared, but it still has valid
  referrers"; builds then fail on missing inputs or assert in derivation-goal.cc:319). Check
  first or roll back. And a failed rename into `.trash-*` is reported as "in use" whatever the
  error (also "file not found", "trash name taken"), so `nix-store --delete` can't repair it.
  Repaired on the box by renaming the `.trash-*` copies back (their contents verified).
- Nix on Windows: meson writes `NIX_MAN_DIR` into `cli-config-private.hh` with backslashes
  (`"..\share\man"`), which C reads as unknown escapes (`-Wunknown-escape-sequence`), so the
  man pages' path becomes `..shareman`. Quote the path (or use `/`) where meson generates it.
- Nix on Windows: build directories (`%TEMP%\nix-build-*`) of failed or killed builds are
  never removed; on the box 23 GB of them piled up over two weeks (2026-12-18).
- Nix on Windows: `nix-env --delete-generations` fails with "Permission denied" on profile
  generation links: they are directory symlinks, which need `RemoveDirectory`, not
  `DeleteFile` (removed by hand with `rmdir` on 2026-12-18).
- Nix on Windows: `nix build -o <link>` / `nix-build -o` don't register their links in
  `gcroots\auto` (it is empty on the box), so result links don't protect their outputs from
  the GC; and `state\temproots` keeps a file per finished process (1285 on the box).
- Nix: with floating CA, two concurrent builds of a derivation whose output isn't
  reproducible both try to register a realisation, and the second fails the whole build
  ("Trying to register a realisation of '…-zip.drv^debug', but we already have another one
  locally", on the box, 2026-12-18). Nix should keep the existing realisation and use it;
  and zip's (and other packages') `debug` outputs want to be reproducible.
- WFVM: registry values a configuration stops declaring are left on the machine ("no longer
  declared, left as it is"), so dropping a setting (TightVNC's, `DisableCAD`, 2026-12-18)
  doesn't undo it; wants a way to declare values to remove, or to remove values a previous
  generation set and the new one doesn't (services already are).
- repkgs' Windows sshd: `ssh -N` (no command, port forwarding only) still starts the default
  shell (a PowerShell banner appears).
- repkgs' LibreOffice: document signing and signature verification (xmlsec + NSS on Linux,
  xmlsec CNG on Windows) build and link but are untested end to end; wants a check that signs
  a document with a throwaway certificate and verifies it.
- tig: packaged for POSIX only; native Windows needs its process, pipe and terminal code
  ported (details in its commit, `3ffea5e`).
- Unmerged, to decide: repkgs `aws-crt-s3` (aws-c-* for Windows, S3 auth in Windows Nix; also
  bumps the Nix pin) with nix `windows-utf8-acp` (non-ASCII file names, `44f5443c1a`); repkgs
  `ssh-uac`; the old `msvc-libs` WIP branch (superseded, deletable); repkgs `rdp-pubkey`
  (`5a270ef`) stays while example-wfvm-config's lock pins it.
- Nix: `nix-env`/buildenv calls two links to the same file a collision (DLL links in
  profiles); entries resolving to the same file should be one.
- Nix: with floating CA, `nix copy` of a closure gives a cache only of the runtime closure's
  realisations, so another machine rebuilds the build-time ones; and a machine that built
  anything itself resolves differently and misses the cache from then on. Today: copy every
  derivation in the build closure (`drv^*`). Better: copy realisations without their
  outputs, or substitute by unresolved derivation.
- repkgs builder: `pe.nu` wraps a `write-launcher` program in a second launcher, overwriting
  its record, when a dependency exports DLL dirs (quake names its engine and data in the
  phase to avoid it). A builder change, so a world rebuild.
- repkgs builder: CMake projects that compare paths as text break when the temp dir comes as
  an 8.3 short name (`JCERIC~1`); boost has a patch (`windows-short-paths.patch`). Better:
  give builds a long-path temp dir (`GetLongPathName` on `TMP`/`NIX_BUILD_TOP`), and drop the
  patch.
- repkgs builder: stripping DWARF made Go binaries unrunnable, so Go links with `-w` on
  Windows; the debug split should cope with Go's PE files instead.
- Binary cache upkeep: refilling it is a hand-run script on the box (build, `nix copy` of
  every `drv^*`, upload); it should be a script in `example-wfvm-config` or a WFVM service,
  writing with Nix's own `s3://` store (aws-crt-cpp, now built; first real upload pending).
- WFVM: services for programs that don't speak to the SCM (nginx, other console daemons):
  a small service shim in repkgs that runs a program and forwards stop.
- WFVM: secrets at activation (from AWS Secrets Manager or the like, as sops-nix), and
  reboot-aware activation; needed for an RDP password, joining a domain or promoting a
  domain controller.
- WFVM's sshd: `scp` to a freshly bootstrapped machine silently copies nothing (sftp
  subsystem?).
- Quake: its game dir is the read-only store, so `config.cfg` and saves can't be written;
  point the engine's writable dir at the user's profile.
- No jig on a Windows build machine: `cc` there is `cc-shim.c` running clang with
  `etc/cc.cfg` (`pkgs/ll/llvm/cc.nu` `shim-cc`), so `PKGS_CC` is read by nothing. Native
  Windows builds (msvc and windows-gnu) get no `cc.*flags`, no `-O2 -g`, no hardening and no
  `-isystem` for dependencies (meson's `has_header` for bzip2 failed that way; CMake and
  pkg-config pass their own paths). TightVNC worked around it in its package, openssl on
  msvc passes `-DOSSL_RELOCATABLE` to Configure. Fix: jig on Windows, or the shim reading
  `PKGS_CC`; either rebuilds every Windows package.
- TightVNC: `mc.exe` is missing, so its event-log message resources are written by hand;
  package Microsoft's message compiler or an equivalent (`windmc`).
- VNC shows the console, which starts at the logon screen: logging on needs a Windows password
  (set over SSH by hand for now). Auto-logon with a random password, as an LSA secret, would
  keep SSH keys the only credential, once WFVM has secrets.
- repkgs builder: a stopped external is a finished one to nushell. Its job control turns a
  SIGSTOPped foreground external into a frozen job and returns at once with exit 0, so a phase
  carries on as if the step had succeeded while the process resumes later in the background
  (LibreOffice's `make build` came back half done when a memory watchdog paused the build).
  `job unfreeze` cannot take it back without a terminal. Repro (nu 0.115.1, no tty):
  `nu -c '^sleep 12; print $env.LAST_EXIT_CODE; job list'` with `pkill -STOP -f "sleep 12"`
  after 3 s prints `0` after 3 s and lists a `frozen` job. Fix in the builder: after each
  external (`x` and the build systems' calls), fail when `job list | where type == frozen` is
  not empty; or turn job control off for the builder's nu. A builder change, so a world
  rebuild. Meanwhile, whatever pauses builds stops compilers, not make or anything nu runs.
- raptor2 and rasqal on MSVC compile the Turtle/SPARQL (and date) parsers their releases ship
  instead of regenerating them, as flex (and bison) have no windows-gnu build-platform package;
  once they do, drop raptor2's `cmake-shipped-parsers.patch` fallback and generate them in
  rasqal's CMake build too.
- redland on MSVC has no SQLite storage: sqlite's autosetup configure wants a build-platform C
  compiler when building for MSVC from windows-gnu.

## cargo-dyndrv (branch `cargo-dyndrv`)

`cargo.dyndrv = true` builds a cargo package as one derivation per crate compile
(docs/design.md). Opt-in per package for now.

- Make it the default for cargo packages once it covers what they need (tests, -sys crates,
  cross), at a moment a mass rebuild is convenient; packages it cannot build opt out with a
  comment saying why.
- Build Rust itself with it, replacing x.py's stage orchestration with derivations per stage
  and per crate, LLVM from `llvm22`. First std (core, alloc, std from `library/`, as
  `-Zbuild-std` does, `RUSTC_BOOTSTRAP=1`) with the bootstrap rustc of the same version,
  assembled into a sysroot that compiles a hello world; then rustc (`compiler/`) as stage 1
  against it, then std again with stage 1.

## LibreOffice (branch `libreoffice`)

- Started 2026-12-17: `pkgs/li/libreoffice` (26.8.3.1, autotools, gbuild in tree, `make
  build`, instdir copied to `lib/libreoffice`), with new `pkgs/fo/fontconfig` (meson,
  `/etc/fonts`) and `pkgs/li/libxslt`. Linux: headless (`--disable-gui`), this set's libraries
  as system ones, LibreOffice's own builds of the rest from download.lst's tarballs (sources.toml);
  OpenSymbol left out (`no-opensymbol.patch`) rather than take the prebuilt `opens___.ttf`.
  Linux: libxslt and fontconfig build; LibreOffice configures and gets well into gbuild
  (externals, UI files, core C++). First compile error was a missing `<iterator>` under
  libc++ (`missing-includes.patch`, likely more to come); not yet built end to end.
- Windows (branch `libreoffice-win`, based on `libreoffice`, with `libreoffice-unbundle`,
  `msvc-libs-clean` and `msvc-clang-cl` merged).
  - The recipe (`windowsPhases` in pkgs/li/libreoffice/package.nix): no autotools build system;
    configure and gbuild under the seed's busybox-w32 sh, with `windows-given-toolchain.patch`
    (configure.ac and the regenerated configure, so no autoconf on Windows; config_host.mk.in;
    gbuild's Windows rules; the midl IDL targets; scp2's macro.pl). A tools dir first on PATH:
    `windows/cygpath.c`; `windows/msvc-args.c` as `clang-cl.exe` and `lld-link.exe` (-l<name>
    to <name>.lib, -L<dir> and pkg-config's /libpath: to /libpath: after /link); pkg-config
    with `--msvc-syntax`; busybox under the applet names configure wants. The dependencies'
    headers and import libraries as `CL` (/imsvc), `LINK` (/libpath:) and `PKG_CONFIG_PATH`
    (INCLUDE and LIB would be overridden by gbuild's make variables of those names), their bin/
    on PATH (xsltproc). On a configure failure the build log gets the failed check.
  - System libraries on Windows as on Linux (all of LibreOffice's that `libreoffice-unbundle`
    unbundles; not fontconfig and FreeType, which Windows LibreOffice does not use), with
    `--with-system-nss` (system by default on Linux only) and the boost library names given.
    configure runs through with all of them; gbuild then compiles thousands of files and links
    a few hundred targets (make -k while bringing it up). Windows-only bundled sources: Skia
    (Windows LibreOffice requires it), libepoxy, IAccessible2, mDNSResponder, meson. CLucene ships no .pc on Windows,
    so CLUCENE_CFLAGS/LIBS are set; the msvc icu has no tools, so buildPkgs.icu (windows-gnu,
    no tests there: they want Python) gives genbrk and friends.
  - The patch: `--with-msvc-tools`, `--with-windows-sdk-dir`, `--with-windows-sdk-version` take
    the runtime and SDK as directories (fetch.windowsSdk with ATL and the SDK tools), CC/CXX
    given (clang-cl); no vswhere, registry, VsDevCmd.bat, MSBuild, devenv, 8.3 names or 32-bit
    compiler (unless CXX_X86_BINARY). `ML_EXE`, `LINK_EXE`, `DUMPBIN_EXPORTS` given (llvm-ml64,
    lld-link, `llvm-readobj --coff-exports`). SOLARINC as `-imsvc` (an `-I` to the runtime's
    headers shadows clang's intrinsics headers), `-I` again for rc and midl. Link tests name
    conftest.exe (busybox-w32's `test -s` does not add .exe as Cygwin's does); CPP/CXXCPP as
    `$CC -E`; jpeglib.h checked after stdio.h. System Python on Windows (`cpython314`, msvc):
    PYTHON_VERSION from it for pyuno's python.exe wrapper. BusyBox cp, FIND/SORT from PATH,
    the Cygwin-zip check only under Cygwin, awk filters as `awk -f` with pipefail, localestr
    through sh.
  - Tools for Windows: `winflexbison` (flex), `zip` (win32 makefile; NUL is no tty), GNU
    `patch` (mingw: gnulib's DIR wrapper and rewinddir; SIZE_MAX in an idx_t sent backup names
    down the 8.3 path and corrupted the heap; binary I/O by default, as ftell() is off on
    LF-only files in text mode), `clang-cl` (branch `msvc-clang-cl`: also `cl.exe` and an
    `lld-link.exe` with the library dirs). uptrack's unpack marks one-letter executables (`g`).
- Hand-run tree on the box (`C:\Users\jcericson\lo-win-*`) for quick iteration of gbuild.
- xmlsec on Windows: a package (pkgs/xm/xmlsec, CMake over upstream's nmake build, the MSCNG
  backend, LibreOffice's tdf#171018 patch), used with --with-system-xmlsec (configure checks
  xmlsec1-mscng on Windows; Library_xsec_xmlsec links XMLSEC_LIBS). libeot is disabled
  (`--disable-eot`): its gbuild project failed to start under busybox-w32.
- gbuild with -k: ~9,500 compiles and ~320 links go through; the last failures were dbalo.dll
  (comphelper's EventHolder instantiation, patched) and xmlsec. Then `libreoffice.install` and
  the python-core-<version> layout pyuno's python.exe expects. .pc files with Unix library
  names for MSVC builds were fixed in their packages (libxml2, libxslt, curl);
  RepositoryExternal.mk names expat and ICU itself.
