# Unpack an archive into `dest` the way sources are stored: if everything sits under one top-level
# directory (tarballs, github zips) that directory becomes `dest`, otherwise (flat zips such as
# deno's releases) the entries land in `dest` as they are. nix/sources.nix runs this at build time (--fetch:
# download the first of $env.urls that answers, tools from $env.unpacker), uptrack's prefetch when
# it computes the hash.
def main [archive?: path, dest?: path, --fetch]: nothing -> nothing {
  if $fetch {
    download ($env.urls | split row " ")
    $env.PATH = [$"($env.unpacker)/bin"]
    unpack archive $env.out
  } else {
    unpack $archive $dest
  }
}

# url and its mirrors (nix/mirrors.nix) in order, the first that answers wins
def download [urls: list<string>]: nothing -> nothing {
  let ok = ($urls | any {|u|
    try { http get --raw --redirect-mode follow --max-time 10min $u | save -f archive; true } catch {|e| print -e $"($u): ($e.msg)"; false }
  })
  if not $ok { error make {msg: $"no url answered: ($urls | str join ' ')"} }
}

# Windows has no executable bit, so bsdtar drops it, and the unpacked tree would not match its
# hash. Nix on Windows keeps the bit in an empty `nix-executable` stream beside a file's data
# (`file:nix-executable`) and reads it back when hashing, so give every executable regular
# file in `archive`'s listing one
def mark-executables [archive: path, stage: path]: nothing -> nothing {
  ^bsdtar -tvf $archive | lines
  | parse -r '^-..x\S*\s+\d+\s+\S+\s+\S+\s+\d+\s+\S+\s+\d+\s+\S+\s+(?<name>.+)$'
  | each {|e|
    let p = $"($stage)/($e.name):nix-executable"
    # nu reads a one-letter last component followed by ':' as a drive (LibreOffice's `g`):
    # such a stream is written by sh
    if ($e.name | path basename | str length) == 1 { ^sh -c ': > "$1"' sh $p } else { "" | save -f $p }
  }
  | ignore
}

def unpack [archive: path, dest: path]: nothing -> nothing {
  let stage = $"($dest).unpack"
  let windows = $nu.os-info.name == "windows"
  mkdir $stage
  ^bsdtar -xf $archive -C $stage --no-same-owner --no-same-permissions
  if $windows { mark-executables $archive $stage }
  # a .deb: the tree is the data.tar member
  let data = (ls $stage | where name =~ '/data\.tar\.[a-z0-9]+$')
  if ($data | length) == 1 and ($"($stage)/debian-binary" | path exists) {
    ^bsdtar -xf $data.0.name -C $stage --no-same-owner --no-same-permissions
    if $windows { mark-executables $data.0.name $stage }
    rm -f $data.0.name $"($stage)/debian-binary" ...(ls $stage | where name =~ '/control\.tar' | get name)
  }
  # the windows seed's unpacker runs on linux too, from nixpkgs' nu and libarchive alone
  if not $windows and (which chmod | is-not-empty) { ^chmod -R u+w,a-st $stage }
  let top = (ls -a $stage)
  if ($top | length) == 1 and $top.0.type == dir {
    mv $top.0.name $dest
    rm -rf $stage
  } else {
    mv $stage $dest
  }
}
