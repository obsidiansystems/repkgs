{
  package,
  platform,
  on,
}:
package {
  name = "ripgrep";
  uses = [ "cargo" ];
  cargo.features = [ "pcre2" ];
  # `rg -z` runs `xz --format=lzma`, which the seed's busybox xz on Windows does not take
  cargo.skipTests = on (platform.os == "windows") [ "misc::compressed_lzma" ];
  bin = [ "rg" ];
}
