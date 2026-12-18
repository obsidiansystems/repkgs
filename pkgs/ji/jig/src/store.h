// Nix store awareness: what counts as immutable, and how store paths enter cache keys.
// The store directory is a compile-time constant (-DJIG_STORE_DIR="..." from builtins.storeDir).
//
// JIG_STORE_IDENTITY=path (default): a store file is identified by its path and store paths in
//   arguments are hashed verbatim - exact and free for an immutable store.
// JIG_STORE_IDENTITY=content: store hashes are masked ("/nix/store/*-name/...") in keys and
//   manifests, and store files are hashed like any other. A rebuilt-but-identical toolchain or
//   dependency then still hits. JIG_STORE_ROOTS is the space-separated list of every store dir
//   the build reads (builder/env.nu store-roots): a masked name maps back to a file through it,
//   and through nothing else.
#pragma once

#ifndef JIG_STORE_DIR
#error "compile with -DJIG_STORE_DIR=\"<nix store dir>\""
#endif

#include <optional>
#include <string>
#include <string_view>
#include <unordered_map>
#include <utility>
#include <vector>

namespace jig {

constexpr size_t kStoreHashLength = 32;  // base-32 characters before the '-' in a store path name
// a Windows path may use either, as `C:\nix\store\…` or `C:/nix/store/…`
#ifdef _WIN32
constexpr const char* kSeparators = "/\\";
#else
constexpr const char* kSeparators = "/";
#endif

class Store {
 public:
  static auto Get() -> Store&;

  [[nodiscard]] auto dir() const -> const std::string& { return dir_; }
  // Nix's state dir next to the store (/nix/store -> /nix/var/nix): where root-owned sockets live
  [[nodiscard]] auto StateDir() const -> std::string { return dir_.substr(0, dir_.find_last_of(kSeparators)) + "/var/nix"; }
  [[nodiscard]] auto identity_by_content() const -> bool { return by_content_; }

  [[nodiscard]] auto IsStorePath(std::string_view path) const -> bool;
  // "/nix/store/<32 hash chars>-name" -> "/nix/store/*-name", every occurrence
  [[nodiscard]] auto MaskHashes(std::string text) const -> std::string;
  // the form a string takes inside a cache key: path-like text lexically normalised ("./a//b/../c"
  // == "a/c", so build systems that spell the same -I differently share entries), then store hashes
  // masked in content mode. Lexical only: never touches the file system, symlinks are not followed.
  [[nodiscard]] auto Key(std::string_view arg) const -> std::string;
  // a whole text (depfile) as stored for later replay: hashes masked in content mode, nothing else
  [[nodiscard]] auto MaskForReplay(std::string text) const -> std::string {
    return by_content_ ? MaskHashes(std::move(text)) : text;
  }
  // Our own output's store hash swapped for a fixed placeholder of the same width, and back. A
  // package embeds its prefix (-DOPENSSLDIR="$out/…", config.h's STARTPERL) and that hash moves
  // whenever any dependency does. Same width, so objects, .rodata and DWARF stay valid either way
  [[nodiscard]] auto MaskOut(std::string bytes) const -> std::string { return SwapOutHash(std::move(bytes), false); }
  [[nodiscard]] auto UnmaskOut(std::string bytes) const -> std::string { return SwapOutHash(std::move(bytes), true); }
  // $NIX_BUILD_TOP swapped for a fixed placeholder, and back, on Windows: no sandbox fixes it at /build
  // there, so every build has its own temp directory. In keys, manifest paths and the text a replay
  // writes (depfile, stderr); not in objects, which -ffile-prefix-map keeps free of it. Elsewhere
  // the identity
  [[nodiscard]] auto MaskBuild(std::string text) const -> std::string { return SwapBuildTop(std::move(text), false); }
  [[nodiscard]] auto UnmaskBuild(std::string text) const -> std::string { return SwapBuildTop(std::move(text), true); }
  // every spelling of $NIX_BUILD_TOP MaskBuild replaces, each with its placeholder
  [[nodiscard]] auto BuildTops() const -> const std::vector<std::pair<std::string, std::string>>& { return build_tops_; }

  // a masked store path back to this build's file via $JIG_STORE_ROOTS and $out, nullopt for a
  // root the build lacks
  [[nodiscard]] auto Resolve(const std::string& masked_path) const -> std::optional<std::string>;
  // every store path in a text (a cached depfile) rewritten to this build's roots
  [[nodiscard]] auto ResolveAll(std::string text) const -> std::string;

  // Identity of a file for manifest validation, nullopt if unreadable. Answers remembered via
  // RememberIdentity (from the daemon, which memoises store files across processes) come first.
  [[nodiscard]] auto InputId(const std::string& path) const -> std::optional<std::string>;
  // store files outside our own $out: immutable for the daemon's purposes, so it may answer for them
  [[nodiscard]] auto DaemonMayIdentify(std::string_view path) const -> bool;
  void RememberIdentity(const std::string& path, std::string identity);
  // Identity of a tool (compiler) for request keys: the directory it sits in, resolved, plus its
  // own name unresolved, as a Key. bin/rustc in two packages are both symlinks to the same
  // `launch` binary, so following the last link would merge them, and the launch package's
  // hash would enter every key. rust-bootstrap/bin/rustc and rust/bin/rustc stay apart by name
  [[nodiscard]] auto ToolId(const std::string& path) const -> std::string;

 private:
  Store();
  std::string dir_ = JIG_STORE_DIR;
  bool by_content_ = false;
  [[nodiscard]] auto SwapOutHash(std::string bytes, bool back) const -> std::string;
  [[nodiscard]] auto SwapBuildTop(std::string text, bool back) const -> std::string;
  // $NIX_BUILD_TOP spelled with / and with \\, each with its placeholder. Empty but on Windows
  std::vector<std::pair<std::string, std::string>> build_tops_;
  std::string out_;       // our own, still mutable, output
  std::string out_hash_;  // its 32 hash characters, "" outside a build
  std::unordered_map<std::string, std::string> masked_to_real_;
  std::unordered_map<std::string, std::string> known_ids_;
};

}  // namespace jig
