# one llvm-project subtree (clang, lld) built standalone against an already built llvm<N>:
# same tarball and pin as that base, its libLLVM linked, its tblgen used
{
  variant,
  pkgs,
  buildPkgs,
  llvm,
  buildLlvm,
  platform,
  on,
}:
let
  windows = platform.os == "windows";
  # CMake writes these into generated test projects, where a Windows store path's backslashes
  # read as escapes (`\P`): forward slashes there, which Windows accepts too
  slashes = s: builtins.replaceStrings [ "\\" ] [ "/" ] (toString s);
in
root: tree:
variant llvm [
  {
    # LLVM is built without Python on Windows, where there is none
    patches.set = on windows [ ./python-optional.patch ];
    cmake.root.set = root;
    cmake.defs.set = {
      LLVM_DIR = slashes "${llvm}/lib/cmake/llvm";
      LLVM_TOOLS_BINARY_DIR = slashes "${buildLlvm}/bin";
      LLVM_TABLEGEN_EXE = slashes "${buildLlvm}/bin/llvm-tblgen";
      LLVM_LINK_LLVM_DYLIB = true;
      BUILD_SHARED_LIBS = false;
      LLVM_INCLUDE_TESTS = false;
      LLVM_PARALLEL_LINK_JOBS = 4;
    };
    # LLVMExports.cmake names ZLIB::ZLIB and zstd in libLLVM's link interface
    dependencies.set = [
      llvm
      pkgs.zlib
      pkgs.zstd
    ];
    buildDependencies.set = on (!windows) [ buildPkgs.cpython ] ++ [ buildLlvm ];
    phases.after.set = { };
    phases.remove.set = [ "cmake.test" ];
  }
  tree
]
