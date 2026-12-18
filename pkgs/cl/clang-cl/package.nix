# bin/clang-cl.exe: the toolchain's clang behind the cl.exe command line, for build systems that
# want an MSVC-style compiler (nmake makefiles, gbuild's Windows half, CMake projects that test
# MSVC). The toolchain's own driver flags (etc/cc.cfg, written by pkgs/ll/llvm/cc.nu) respelled
# for the cl driver and compiled into the same cc-shim.c as `cc`; clang-cl finds lld-link beside
# itself for -fuse-ld=lld; bin/cl.exe is the same. bin/lld-link.exe: the linker with the library
# dirs clang-cl would pass.
{ package, toolchain }:
package {
  name = "clang-cl";
  version = "1";
  source = ./.;
  platforms.abi = [ "msvc" ];
  phases = [
    {
      name = "build";
      run = ''
        let out = $c.out
        mkdir $"($out)/bin"
        let gnu = (open --raw '${toolchain}/etc/cc.cfg' | lines | where { $in != "" })
        # the GNU driver's spellings of the sysroot options, and what cl's driver calls them
        let rename = {
          "-Xmicrosoft-visualc-tools-root": "/vctoolsdir"
          "-Xmicrosoft-windows-sdk-root": "/winsdkdir"
          "-Xmicrosoft-windows-sdk-version": "/winsdkversion"
          "-ivfsoverlay": "-vfsoverlay"
        }
        let cfg = ($gnu
          | where { $in !~ '^-(rtlib|unwindlib)=' and $in != "-no-canonical-prefixes" }
          | each {|f| if ($f | str starts-with "-isystem") { $"/imsvc($f | str substring 8..)" } else { $rename | get -o $f | default $f } })
        # on the shim's command line rather than in a config file, which would name $out
        let args = ([-no-canonical-prefixes] ++ ($cfg | each { $"\"($in)\"" }) | str join " ")
        (x cc -O2 $"-DTOOL=\"('${toolchain.llvm}/bin/clang-cl.exe' | str replace -a '\' '/')\"" $"-DARGS=\"($args | str replace -a '"' '\"')\""
          '${toolchain.shim}' -o $"($out)/bin/clang-cl.exe")
        # cl.exe too: midl runs the C preprocessor by that name (/cpp_cmd otherwise)
        cp $"($out)/bin/clang-cl.exe" $"($out)/bin/cl.exe"
        # lld-link with the runtime's and the SDK's library dirs, for build systems that link
        # by calling the linker itself (CMake's MSVC rules), where clang-cl would have named them
        let after = {|k| $cfg | get (($cfg | enumerate | where item == $k | get 0.index) + 1) }
        let crt = (do $after /vctoolsdir); let sdk = (do $after /winsdkdir); let v = (do $after /winsdkversion)
        let arch = ({x86_64: x64, aarch64: arm64} | get $c.platform.cpu)
        let libpaths = ([$"($crt)/lib/($arch)" $"($sdk)/lib/($v)/um/($arch)" $"($sdk)/lib/($v)/ucrt/($arch)"]
          | each { $"\"/libpath:($in)\"" } | str join " ")
        (x cc -O2 $"-DTOOL=\"('${toolchain.llvm}/bin/lld-link.exe' | str replace -a '\' '/')\"" $"-DARGS=\"($libpaths | str replace -a '"' '\"')\""
          '${toolchain.shim}' -o $"($out)/bin/lld-link.exe")
        # smoke test: C and C++ with the STL, linked by lld-link
        "#include <stdio.h>\nint main(void) { puts(\"clang-cl ok\"); }\n" | save -f hello.c
        "#include <string>\n#include <iostream>\nint main() { std::cout << std::string(\"clang-cl++ ok\") << std::endl; }\n" | save -f hello.cpp
        x $"($out)/bin/clang-cl.exe" /nologo /O2 /MD hello.c /Fe:hello.exe
        x $"($out)/bin/clang-cl.exe" /nologo /EHsc /MD hello.cpp /Fe:hello++.exe
        x $"($out)/bin/clang-cl.exe" /nologo /O2 /MD /c hello.c /Fo:hello.obj
        x $"($out)/bin/lld-link.exe" /nologo hello.obj /out:hello-linked.exe
        x ./hello-linked.exe
        x ./hello.exe
        x ./hello++.exe
      '';
    }
  ];
  exports = false;
}
