// The C/C++ compiler entry point (argv[0] = cc, c++, gcc, g++, clang, clang++).
//
// Cached: `cc -c x.c` (the object), `cc x.c -o x` with no object inputs (configure and cmake
// probes), `cc *.o *.a -o x` (a link: keyed on the InputId of every object argument, lld's
// --dependency-file adds crt files, -l libraries and linker scripts to the manifest), `cc -E x.c`
// and `cc -S x.c` (configure's preprocessor probes: the text, to stdout when no -o), and compile
// *failures* whose inputs are all known. Never cached: -M runs, several sources at once,
// sources mixed with objects, @response files, a failure caused by something absent (missing
// header, any link error) that a later build might provide.
//
// Under the names clang-cl and cl the command line is cl's (ParseClInvocation): only `/c` of one
// source to one object is cached, /showIncludes' stdout stored and replayed like a depfile. Links,
// /E /P /EP /Zs, PCH (/Yc /Yu), listings (/FA /Fa) and /clang:-M… run uncached.
#pragma once

#include <filesystem>
#include <span>
#include <string>
#include <string_view>
#include <vector>

namespace jig {

struct Invocation {
  std::vector<std::string> args;      // passed to the real compiler
  std::vector<std::string> key_args;  // what influences the output: all but -o, depfile options, the source
  std::string source;                 // the one translation unit, or the output name of a link (log label)
  std::vector<std::string> inputs;    // object/archive/shared-object arguments of a link
  std::vector<std::string> pch;       // -include-pch files: build-tree binaries no manifest header covers
  std::filesystem::path output;       // object for -c, text for -E/-S, else the executable / shared object
  bool compile_only = false;          // -c, -S or -E: one translation unit in, one file out, no link
  bool to_stdout = false;             // -E without -o
  bool link_one = false;              // one source straight to an executable, no object inputs
  bool link = false;                  // objects only
  bool cacheable = true;
  bool query = false;  // asks the compiler something instead of building: -v, -dM, -print-*, -E of no file
  // depfile requested by the build system (-MD/-MMD/-MF/-MT/-Wp,-MD,…): left out of the key,
  // cached as an extra artifact so a hit reproduces it
  bool wants_depfile = false;
  std::filesystem::path depfile;
  std::string depfile_target;  // -MT/-MQ value, written into a replayed depfile
  bool cl = false;             // clang-cl's command line: what jig adds is spelt for it
  bool show_includes = false;  // cl's /showIncludes: the compiler's stdout is an output too
};

auto ParseInvocation(std::span<const std::string> args) -> Invocation;
// the same for clang-cl's (cl.exe's) command line, where `-x` and `/x` are one option
auto ParseClInvocation(std::span<const std::string> args) -> Invocation;
// argv[0] names clang-cl or cl
auto IsClName(std::string_view name) -> bool;

auto RunCcMode(std::string_view argv0, std::span<const std::string> raw_args, const std::string& socket_path) -> int;

}  // namespace jig
