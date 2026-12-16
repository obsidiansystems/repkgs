use core.nu *

# what the projects read from the solution and paths.targets (an import builder/msbuild.nu
# leaves to the toolset, by its extension): Visual Studio's $(SolutionDir), the tree's paths,
# the vcpkg-built libraries by our names (LibreSSL's crypto, zlib's static zs). Dashes in
# names become underscores (`config`)
export def --env properties []: nothing -> nothing {
  let c = (ctx)
  let sln = $"($c.src)/contrib/win32/openssh/"
  let props = {
    Configuration: Release, Platform: x64, PlatformToolset: ClangCL
    SolutionDir: $sln, VcpkgTriplet: ""
    OpenSSH_Src_Path: $"($c.src)/", OpenSSH_Bin_Path: $"($c.build)/bin/", OpenSSH_Lib_Path: $"($c.build)/lib/"
    LibreSSL_Path: $"(dep-root libressl 'its headers')/", ZLib_Path: $"(dep-root zlib 'its headers')/include"
    UseOpenSSL: "true", SSLLib: "crypto.lib;", ZLibName: "zs.lib", MinimalCoreWin: "false"
    AdditionalDependentLibs: (open --raw $"($sln)paths.targets" | parse -r '<AdditionalDependentLibs>(?<v>[^<]*)<' | get 0.v)
  }
  $env.PKGS_CTX = ($c | upsert spec.vcxproj.properties ($props | merge $c.spec.vcxproj.properties))
}

# config.ps1: config.h is config.h.vs, and crtheaders.h names the CRT's own stdio.h & co. by
# path, for win32compat/inc's wrappers of the same names to include
export def config []: nothing -> nothing {
  let c = (ctx)
  # builder/msbuild.nu reads $(Name) as a word: properties with dashes (OpenSSH-Src-Path,
  # LibreSSL-Path) renamed with underscores, where they are set and where they are read
  let projects = (files $"($c.src)/contrib/win32/openssh/*.{vcxproj,targets,props}")
  let deps = [(dep-root libressl "its headers and crypto.lib") (dep-root zlib "its headers and zs.lib")]
  let names = ($projects | each { open --raw $in | parse -r '\$\((?<n>\w+(?:-\w+)+)\)' | get n } | flatten | uniq)
  for f in $projects {
    edit $f {
      let text = $in
      # MSVC options clang would take for files (/Gy: -ffunction-sections is the toolchain's,
      # /ZH:SHA_256 a PDB checksum) make way for what clang needs over cl.exe: these let by with a
      # warning, and the intrinsics declared before Debug.h & co. empty __attribute__ (clang for the
      # msvc target is no __GNUC__), tentative definitions common as cl.exe has them (agent.c's
      # beside ssh-sk-client.c's initialized ones). /debugtype:cv,fixup has a comma that -Wl,
      # would split on
      let clang = [
        -Wno-error=incompatible-pointer-types -Wno-error=incompatible-function-pointer-types
        -Wno-error=int-conversion -Wno-error=implicit-function-declaration -Wno-error=implicit-int
        -include intrin.h -fcommon
      ]
      let text = ($text | str replace -a "/Gy /ZH:SHA_256 " $"($clang | str join ' ') " | str replace -a "/debugtype:cv,fixup " "")
      # the C runtime as a DLL (/MD), as LibreSSL and zlib are built: upstream links all of it with
      # the static one (/MT)
      let text = ($text | str replace -a "<RuntimeLibrary>MultiThreaded</RuntimeLibrary>" "<RuntimeLibrary>MultiThreadedDLL</RuntimeLibrary>")
      # <IncludePath> (VC++ Directories, searched after the item's own) is win32compat\inc,
      # whose POSIX headers builder/msbuild.nu does not see there: the end of the item's list.
      # Upstream finds LibreSSL and zlib under vcpkg_installed, ours are the dependencies
      let vc = ($text | parse -r '<IncludePath>(?<p>[^<]*)<' | get -o 0.p | default ""
        | str replace -a '$(VC_IncludePath);' "" | str replace -a '$(WindowsSDK_IncludePath);' "")
      let inc = ($vc + ($deps | each { $in + "/include" } | str join ";"))
      let lib = ($deps | each { $in + "/lib" } | str join ";")
      let text = ($text
        | str replace -a '%(AdditionalIncludeDirectories)' $"%\(AdditionalIncludeDirectories\);($inc)"
        | str replace -a '%(AdditionalLibraryDirectories)' $"%\(AdditionalLibraryDirectories\);($lib)")
      # the toolset's TargetName is $(ProjectName), which builder/msbuild.nu leaves at the file
      # name: win32iocompat.vcxproj is posix_compat.lib
      let pn = ($text | parse -r '<ProjectName>(?<n>[^<]*)</ProjectName>' | get -o 0.n)
      let text = (if $pn == null or ($text =~ '<TargetName>') { $text } else {
        $text | str replace $"<ProjectName>($pn)</ProjectName>" $"<ProjectName>($pn)</ProjectName><TargetName>($pn)</TargetName>"
      })
      # MSBuild gives every item the item definitions, wherever they stand; builder/msbuild.nu only
      # those before it. The projects list their sources first: moved to the end
      let groups = ($text | parse -r '(?s)(?<g><ItemGroup>.*?</ItemGroup>)' | get g)
      let text = ($groups | reduce -f $text {|g, t| $t | str replace $g ""}
        | str replace '<Import Project="$(VCTargetsPath)\Microsoft.Cpp.targets" />' (($groups | str join "\n") + "\n" + '<Import Project="$(VCTargetsPath)\Microsoft.Cpp.targets" />'))
      $names | reduce -f $text {|n, t|
        let u = ($n | str replace -a "-" "_")
        [["$(" ")"] ["<" ">"] ["</" ">"] ["<" " "]] | reduce -f $t {|w, t| $t | str replace -a $"($w.0)($n)($w.1)" $"($w.0)($u)($w.1)" }
      }
    }
  }
  # LibreSSL has EVP_DigestSign and EVP_DigestVerify, which config.h.vs leaves to openssl-compat.c
  # (beside a DLL's import library that does not clash; with the static crypto.lib it does)
  (open --raw $"($c.src)/contrib/win32/openssh/config.h.vs") + "\n#define HAVE_EVP_DIGESTSIGN 1\n#define HAVE_EVP_DIGESTVERIFY 1\n" | save -f $"($c.src)/config.h"
  let dirs = ("" | ^cc -xc -E -v - -o NUL | complete | get stderr | lines
    | skip until { $in =~ '^#include <...> search starts here' } | skip 1
    | take until { $in =~ '^End of search list' } | each { str trim })
  let defs = ([stdio.h string.h sys/types.h ctype.h stdlib.h sys/stat.h fcntl.h time.h] | each {|h|
    let d = ($dirs | where { $"($in)/($h)" | path exists } | first)
    $"#define  ($h | str uppercase | str replace -a '.' '_' | str replace -a '/' '_')  \"($d | str replace -a '\' '/')/($h)\""
  })
  ["/* config.ps1's, from the compiler's search list */"] ++ $defs | str join "\n" | save -f $"($c.src)/contrib/win32/win32compat/inc/crtheaders.h"
}

# the static libraries the programs link by name, before them
export def libs []: nothing -> nothing {
  let c = (ctx)
  let libs = (open $"($c.build)/projects.json" | where kind == StaticLibrary | get implib)
  x ninja -C $c.build $"-j($c.njobs)" ...$libs
}

# the static libraries are the build's own. Beside the programs as in upstream's zip: the
# event log manifest (`wevtutil im` registers the OpenSSH provider sshd logs to) and the
# sshd_config the service copies to %ProgramData%\ssh on first start. In bin/.real, where
# finish puts the programs behind their launchers: sshd looks next to itself
export def layout []: nothing -> nothing {
  let c = (ctx)
  rm -rf $"($c.out)/lib"
  let sln = $"($c.src)/contrib/win32/openssh"
  mkdir $"($c.out)/bin/.real"
  cp $"($sln)/openssh-events.man" $"($c.out)/bin/.real/"
  cp $"($sln)/sshd_config" $"($c.out)/bin/.real/sshd_config_default"
}
