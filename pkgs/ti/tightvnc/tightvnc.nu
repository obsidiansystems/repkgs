use core.nu *

# what the projects read from Visual Studio's solution: their OutDir is $(SolutionDir)$(Platform)\..
export def --env properties []: nothing -> nothing {
  let c = (ctx)
  let props = {Configuration: Release, Platform: x64, SolutionDir: $"($c.src)/"}
  $env.PKGS_CTX = ($c | upsert spec.vcxproj.properties ($props | merge $c.spec.vcxproj.properties))
}

# what mc.exe makes of win-event-log/MessageProvider.mc (MSBuild's MessageCompiler item, which
# builder/msbuild.nu does not run): the header with the message ids, the message table and the
# script tvnserver.vcxproj compiles. Four messages, each "%1" (an insertion string), facility
# Runtime (2): three Success (severity 0) from 0x100, one Error (severity 3)
export def messages []: nothing -> nothing {
  let dir = $"((ctx).src)/win-event-log"
  let ids = [[name id]; [MSG_SUCCESS_MESSAGE 00020100] [MSG_INFO_MESSAGE 00020101] [MSG_WARNING_MESSAGE 00020102] [MSG_ERROR_MESSAGE C0020103]]
  $ids | each {|m| $"#define ($m.name) \(\(DWORD\)0x($m.id)L\)" }
  | str join "\n" | $in + "\n" | save -f $"($dir)/MessageProvider.h"
  # MESSAGE_RESOURCE_DATA: the block count, a {low id, high id, offset} per run of consecutive ids,
  # then per message {length, flags (0: ANSI), text padded to 4 bytes}
  let dw = {|n: int| $n | into binary | bytes at 0..3 }
  let w = {|n: int| $n | into binary | bytes at 0..1 }
  let entry = (bytes build (do $w 12) (do $w 0) ("%1\r\n" | into binary) 0x[00000000])
  bytes build (do $dw 2) (do $dw 0x00020100) (do $dw 0x00020102) (do $dw 28) (do $dw 0xC0020103) (do $dw 0xC0020103) (do $dw 64) $entry $entry $entry $entry
  | save -f $"($dir)/MSG00409.bin"
  "LANGUAGE 0x9,0x1\n1 11 \"MSG00409.bin\"\n" | save -f $"($dir)/MessageProvider.rc"
}

# Visual Studio's resource editor saves UTF-16 (resource.h, the .rc scripts), which clang's
# preprocessor does not read: UTF-8, their non-ASCII is in comments
export def reencode []: nothing -> nothing {
  for f in (files $"((ctx).src)/**/*.{h,rc}") {
    let raw = (open --raw $f | into binary)
    if ($raw | bytes starts-with 0x[FFFE]) {
      $raw | bytes at 2.. | decode utf-16le | save -f $f
    }
  }
}

# every project's Release|x64 is <CharacterSet>Unicode</CharacterSet>, which builder/msbuild.nu
# does not read. The address of a temporary taken (`&Dimension(..)` passed for a pointer) is a
# Microsoft extension, an error without -fms-extensions. In each project's compile settings, which
# set no AdditionalOptions of their own. Not `cc.cflags`: on this box jig did not add them (no
# __OPTIMIZE__ either, from its own -O2)
export def options []: nothing -> nothing {
  let opts = "-DUNICODE -D_UNICODE -fms-extensions -Wno-address-of-temporary"
  for f in (files $"((ctx).src)/*/*.vcxproj") {
    edit $f { str replace -a "<ClCompile>" $"<ClCompile><AdditionalOptions>($opts) %\(AdditionalOptions\)</AdditionalOptions>" }
  }
}

# lib.exe folds the libraries a static library's <Lib> names into it, builder/msbuild.nu reads only
# <Link>: the server links them itself
export def libs []: nothing -> nothing {
  let libs = (files $"((ctx).src)/*/*.vcxproj" | each { open --raw $in | parse -r '(?s)<Lib>\s*<AdditionalDependencies>(?<l>[^<]*)<' | get l } | flatten
    | each { split row ";" } | flatten | where { $in =~ '\.lib$' } | uniq)
  edit $"((ctx).src)/tvnserver/tvnserver.vcxproj" { str replace -a "<AdditionalDependencies>comctl32.lib;" $"<AdditionalDependencies>comctl32.lib;($libs | str join ';');" }
}

# what cl.exe lets by and clang does not: a dependent type named without `typename`, the address
# of a temporary StringStorage (which -Wno-address-of-temporary leaves an error), a string
# literal passed for a `PVOID`
export def clang []: nothing -> nothing {
  edit $"((ctx).src)/util/ListenerContainer.h" { str replace -a "    vector<T>::iterator it;" "    typename vector<T>::iterator it;" }
  edit $"((ctx).src)/tvnserver-app/TvnService.cpp" {
    str replace "m_winServiceEvents->onFailedServiceStart(&StringStorage(e.getMessage()));" "StringStorage message(e.getMessage()); m_winServiceEvents->onFailedServiceStart(&message);"
  }
  edit $"((ctx).src)/desktop/WallpaperUtil.cpp" { str replace "SystemParametersInfo(SPI_SETDESKWALLPAPER, 0, _T(\"\"), 0)" "SystemParametersInfo(SPI_SETDESKWALLPAPER, 0, (PVOID)_T(\"\"), 0)" }
}

# the static libraries are the build's own, linked into the server
export def layout []: nothing -> nothing {
  rm -rf $"((ctx).out)/lib"
}
