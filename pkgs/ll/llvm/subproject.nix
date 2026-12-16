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
in
root: tree:
variant llvm [
  {
    # LLVM is built without Python on Windows, where there is none
    patches.set = on windows [ ./python-optional.patch ];
    cmake.root.set = root;
    cmake.defs.set =
      # CMake writes LLVM_DIR into generated test projects, where a Windows store path's
      # backslashes read as escapes (`\P`), and they appear only at build time (the drv holds a
      # placeholder). There find_package finds llvm through CMAKE_PREFIX_PATH instead, as a
      # CMake path, and LLVMConfig.cmake supplies the tools: Windows builds are native
      on (!windows) {
        LLVM_DIR = "${llvm}/lib/cmake/llvm";
        LLVM_TOOLS_BINARY_DIR = "${buildLlvm}/bin";
        LLVM_TABLEGEN_EXE = "${buildLlvm}/bin/llvm-tblgen";
      }
      // {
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
