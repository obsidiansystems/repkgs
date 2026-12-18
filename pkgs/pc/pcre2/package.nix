{
  package,
  pkgs,
  platform,
}:
package {
  name = "pcre2";
  uses = [ "cmake" ];
  tests.separate = true;
  cmake.defs = {
    PCRE2_SUPPORT_JIT = true;
    PCRE2_BUILD_PCRE2_16 = true;
    PCRE2_BUILD_PCRE2_32 = true;
    PCRE2GREP_SUPPORT_CALLOUT_FORK = false; # test execs /bin/echo
    # msvc: the static library and the DLL's import library would both be pcre2-8.lib (CMake
    # tells them apart only for its MSVC, not clang)
    BUILD_STATIC_LIBS = platform.libc != "msvc";
  };
  dependencies = [
    pkgs.zlib
    pkgs.bzip2
  ];
}
