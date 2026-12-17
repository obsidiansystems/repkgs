# Flattens Nix into one directory, as a plain program's installation is, and runs mkmsi.
#   installer.nu <out> <version>
# $env.INSTALLER_NIX: the nix package, $env.INSTALLER_UPGRADE_CODE: the MSI's upgrade code.

def main [out: string, version: string] {
  if ($version !~ '^\d+\.\d+(\.\d+)?$') { error make {msg: $"MSI versions are numeric: ($version)"} }
  let nix = ($env.INSTALLER_NIX | str replace -a '/' '\')
  let store = ($nix | path dirname)

  let bin = ($env.PWD | path join stage bin)
  mkdir $bin
  # the real executables, not the launchers that find their DLLs through the store, and the DLLs
  # beside them: the package's own as files, other store objects' as links, copied as the files
  # they lead to
  ls ($nix | path join bin .real) | where type in [file symlink] | each {|e|
    cp ($e.name | path expand) ($bin | path join ($e.name | path basename))
  }
  # every DLL directory the launchers put on PATH, the same for all of them; the first DLL by a
  # name wins, as on PATH
  let launch = (open --raw ($nix | path join bin .nix.exe.launch) | from json)
  let dirs = ($launch.env.PATH.prepend | each {|d|
    $d | str replace '{root}' $nix | str replace '{store}' $store | str replace -a '/' '\'
  } | uniq)
  for d in $dirs {
    for f in (ls $d | where type == file | get name | where {|f| ($f | path parse).extension == dll }) {
      let to = ($bin | path join ($f | path basename))
      if not ($to | path exists) { cp $f $to }
    }
  }
  print $"(ls $bin | length) files in bin"

  mkdir $out
  (^mkmsi -o ($out | path join $"nix-($version)-x86_64.msi")
    --name $"Nix ($version)" --version $version --manufacturer "repkgs"
    --upgrade-code $env.INSTALLER_UPGRADE_CODE
    --root 'NIXROOT=ProgramFiles64Folder\Nix' --root-path 'C:\Program Files\Nix'
    --tree $"bin=($bin)")
}
