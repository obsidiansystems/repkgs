# bin/clang-cl.exe: the toolchain's clang behind the cl.exe command line, for build systems that
# want an MSVC-style compiler (nmake makefiles, gbuild's Windows half). The toolchain's own driver
# flags (etc/cc.cfg, written by pkgs/ll/llvm/cc.nu) respelled for the cl driver and compiled into
# the same cc-shim.c as `cc`; clang-cl finds lld-link beside itself for -fuse-ld=lld.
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
        # smoke test: C and C++ with the STL, linked by lld-link
        "#include <stdio.h>\nint main(void) { puts(\"clang-cl ok\"); }\n" | save -f hello.c
        "#include <string>\n#include <iostream>\nint main() { std::cout << std::string(\"clang-cl++ ok\") << std::endl; }\n" | save -f hello.cpp
        x $"($out)/bin/clang-cl.exe" /nologo /O2 /MD hello.c /Fe:hello.exe
        x $"($out)/bin/clang-cl.exe" /nologo /EHsc /MD hello.cpp /Fe:hello++.exe
        x ./hello.exe
        x ./hello++.exe
      '';
    }
  ];
  exports = false;
}
