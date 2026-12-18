{
  package,
  pkgs,
  buildPkgs,
  platform,
  on,
}:
let
  # Windows' own TLS, as Git for Windows uses, on a Windows build machine and for the msvc ABI
  schannel = platform.os == "windows" && (!platform.cross || platform.abi == "msvc");
in
package {
  name = "curl";
  uses = [ "cmake" ];
  cmake.tool = buildPkgs.cmake-bootstrap; # cmake links this
  cmake.defs = {
    CURL_USE_OPENSSL = true;
    CURL_USE_LIBPSL = false;
    CURL_USE_LIBSSH2 = false;
    BUILD_LIBCURL_DOCS = false;
    BUILD_MISC_DOCS = false;
    ENABLE_CURL_MANUAL = false;
    CURL_CA_BUNDLE = "/etc/ssl/certs/ca-certificates.crt";
    CURL_CA_PATH = "/etc/ssl/certs";
    CURL_CA_SEARCH_SAFE = true;
  }
  // on (platform.os == "windows") {
    # the Windows certificate store; a bundle path, even absent, fails every handshake
    CURL_CA_NATIVE = true;
    CURL_CA_BUNDLE = "none";
    CURL_CA_PATH = "none";
  }
  // on schannel {
    CURL_USE_OPENSSL = false;
    CURL_USE_SCHANNEL = true;
  };
  tests.run = false; # needs perl + python impacket + minutes
  phases.after."cmake.install" = [
    {
      # `curl-config --cc` would echo the build compiler's store path
      name = "curl-config";
      run = ''
        let f = $"($c.out)/bin/curl-config"
        let text = (open --raw $f | str replace -r "echo '[^']*/bin/cc(\\.exe)?'" "echo 'cc'")
        $text | save -f $f
      '';
    }
  ]
  # for MSVC the import library is libcurl_imp.lib, but the .pc says -lcurl
  ++ on (platform.abi == "msvc") [
    {
      name = "msvc-pc-libs";
      run = ''
        let f = $"($c.out)/lib/pkgconfig/libcurl.pc"
        open --raw $f | str replace -r '-lcurl\b' '-llibcurl_imp' | save -f $f
      '';
    }
  ];
  dependencies = [
    pkgs.zlib
    pkgs.zstd
  ]
  ++ on (!schannel) [ pkgs.openssl ];
  # for curl's generated docs, which are off on a Windows build machine, without perl
  buildDependencies = on (!schannel) [ buildPkgs.perl ];
}
