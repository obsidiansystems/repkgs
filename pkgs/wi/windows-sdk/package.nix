# MSVC CRT + STL, UCRT and the Windows SDK for one cpu as {crt,sdk}/, what `clang -target
# *-windows-msvc /winsysroot` expects, plus ATL (crt/atlmfc/) and the SDK tools (sdk/bin/):
# fetched payload by payload off the Visual Studio manifest (builder/fetch/winsdk.nu), nothing
# compiled. Unfree, stays out of the public cache.
{
  package,
  fetch,
  sources,
  platform,
}:
package {
  name = "windows-sdk";
  # Microsoft ships the SDK and CRT libs for x64 and arm64 only. mingw-w64 is its own SDK
  platforms.cpu = [
    "x86_64"
    "aarch64"
  ];
  platforms.abi = [ "msvc" ];
  source = fetch.windowsSdk {
    manifest = sources.fetch "default";
    arch = platform.cpu;
    # for packages that want more than the toolchain sysroot: ATL, and midl.exe and rc.exe
    extras = [
      "atl"
      "tools"
    ];
  };
  phases = [
    {
      name = "install";
      # the C++/CLI runtime among the redistributable DLLs is .NET code, importing mscoree.dll,
      # which no SDK import library names: left out
      run = ''
        mkdir $c.out
        cp -r $"($c.src)/crt" $"($c.src)/sdk" $c.out
        ^chmod -R u+w $c.out
        cd $c.out
        glob "crt/**/Microsoft.VisualC.STLCLR.dll" | each {|f| rm $f } | ignore
      '';
    }
  ];
  exports = false;
}
