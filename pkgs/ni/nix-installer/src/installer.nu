# Stages what the MSI carries besides the store paths, and runs mkmsi.
#   installer.nu <src> <out> <version>
# $env.INSTALLER_CLOSURE: the closure (exportReferencesGraph's list), $env.INSTALLER_ROOTS: the
# paths for the default profile, as JSON, $env.INSTALLER_UPGRADE_CODE: the MSI's upgrade code.

def win []: string -> string { str replace -a '/' '\' }

# every file below a directory, hidden ones (bin\.real) too
def files-under [d: string]: nothing -> list<string> {
  ls -a $d | each {|e| if $e.type == dir { files-under $e.name } else { [$e.name] } } | flatten
}

def main [src: string, out: string, version: string] {
  let closure = (open --raw $env.INSTALLER_CLOSURE | from json)
  let roots = ($env.INSTALLER_ROOTS | from json | each { win })
  let store = ($closure.0.path | win | path dirname)
  # the MSI installs under CommonAppDataFolder\nix, so the store must be ProgramData's
  if ($store | path basename) != store or ($store | path dirname | path basename) != nix {
    error make {msg: $"store ($store) is not <ProgramData>\\nix\\store"}
  }
  let root = ($store | path dirname)
  if ($version !~ '^\d+\.\d+(\.\d+)?$') { error make {msg: $"MSI versions are numeric: ($version)"} }
  let nix = ($roots | first)
  let profile = $"($root)\\var\\nix\\profiles\\default"

  let stage = ($env.PWD | path join stage)
  mkdir ($stage | path join installer) ($stage | path join conf)
  cp ($src | path join nix.conf) ($stage | path join conf)

  # nix-store --load-db's format: path, NAR hash, NAR size, deriver (none), the references
  $closure | each {|p|
    [($p.path | win) $p.narHash ($p.narSize | into string) "" ($p.references | length | into string)]
    ++ ($p.references | sort | each { win })
  } | flatten | str join "\n" | $in + "\n" | save -f ($stage | path join installer reginfo)

  # Nix on Windows keeps the executable bit as an empty `nix-executable` stream, part of what the
  # NAR hash covers. An MSI installs plain files, so install.cmd puts the streams back first
  let exes = ($closure.path | each { win } | each {|p|
    if ($p | path type) == dir { files-under $p } else { [$p] }
  } | flatten | where {|f| $"($f):nix-executable" | path exists } | sort)
  print $"($exes | length) executable files"

  let q = {|s| $"\"($s)\"" }
  [
    "@echo off"
    "setlocal"
    ...($exes | each {|f| $"type nul > \"($f):nix-executable\"" })
    $"if not exist \"($root)\\var\\nix\\profiles\" mkdir \"($root)\\var\\nix\\profiles\""
    $"\"($nix)\\bin\\nix-store.exe\" --load-db < \"%~dp0reginfo\""
    "if errorlevel 1 exit /b 1"
    $"\"($nix)\\bin\\nix-env.exe\" -p \"($profile)\" -i ($roots | each { do $q $in } | str join ' ')"
    "if errorlevel 1 exit /b 1"
    "exit /b 0"
  ] | str join "\r\n" | $in + "\r\n" | save -f ($stage | path join installer install.cmd)

  # the default profile's links go, so the PATH entry names nothing; the store and Nix's database
  # stay, as on Unix
  let profiles = $"($root)\\var\\nix\\profiles"
  [
    "@echo off"
    $"for /d %%l in \(\"($profiles)\\default-*-link\"\) do rmdir \"%%l\""
    $"for %%l in \(\"($profiles)\\default-*-link\"\) do del /q \"%%l\""
    $"rmdir \"($profile)\" 2>nul"
    $"del /q \"($profile)\" 2>nul"
    "exit /b 0"
  ] | str join "\r\n" | $in + "\r\n" | save -f ($stage | path join installer uninstall.cmd)

  let run = {|script| $"\"[System64Folder]cmd.exe\" /d /c \"\"[NIXROOT]installer\\($script).cmd\" > \"[NIXROOT]installer\\($script).log\" 2>&1\"" }
  mkdir $out
  (^mkmsi -o ($out | path join $"nix-($version)-x86_64.msi")
    --name $"Nix ($version)" --version $version --manufacturer "repkgs"
    --upgrade-code $env.INSTALLER_UPGRADE_CODE
    --root 'NIXROOT=CommonAppDataFolder\nix' --root-path $root
    --tree $"installer=($stage | path join installer)"
    --tree $"conf=($stage | path join conf)"
    ...($closure.path | each { win } | each {|p| ["--tree" $"store\\($p | path basename)=($p)"] } | flatten)
    --path-append '[NIXROOT]var\nix\profiles\default\bin'
    --install-action (do $run install)
    --uninstall-action (do $run uninstall))
}
