# flex 2.6.4 ported to Windows (no fork, pipes or <regex.h>) from winflexbison: the flex this set
# has for Windows, as `flex.exe`. Its CMakeLists.txt wants MSVC, so cl's spelling: clang-cl.
{
  package,
  pkgs,
}:
package {
  name = "winflexbison";
  platforms.abi = [ "msvc" ];
  uses = [ "cmake" ];
  patches = [ ./clang-cl-extension.patch ];
  cmake.defs = {
    CMAKE_C_COMPILER = "${pkgs.clang-cl}/bin/clang-cl.exe";
    CMAKE_CXX_COMPILER = "${pkgs.clang-cl}/bin/clang-cl.exe";
    # cmake_minimum_required(VERSION 3.0.0), which current CMake refuses
    CMAKE_POLICY_VERSION_MINIMUM = "3.5";
    CMAKE_LINKER = "${pkgs.clang-cl}/bin/lld-link.exe";
    # no mt.exe: CMake embeds a manifest only when the link asks for one
    CMAKE_EXE_LINKER_FLAGS = "/MANIFEST:NO";
  };
  # flex alone: LibreOffice has bison from this set, and win_bison's gnulib obstack does not build
  # under clang-cl
  phases.replace."cmake.build" = [
    {
      name = "build";
      run = ''x cmake --build . --target win_flex $"-j($c.njobs)"'';
    }
  ];
  # no install rules: the programs land in bin/Release of the source tree
  phases.replace."cmake.install" = [
    {
      name = "install";
      run = ''
        mkdir $"($c.out)/bin"
        cp (glob $"($env.NIX_BUILD_TOP | str replace -a '\\' '/')/**/bin/Release/win_flex.exe" | first) $"($c.out)/bin/flex.exe"
      '';
    }
  ];
  tests.version = "--version";
}
