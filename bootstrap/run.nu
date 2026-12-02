# Derivation entry point: export the structured attrs as environment (lists space-joined, that
# is how recipes split them), run the recipe, print the compile-cache summary, then clear
# group/other write bits on $out (the sandbox umask leaves them set, the daemon rejects that).
def main [
  recipe: path  # bootstrap/<name>.nu to run with lib.nu beside it
]: nothing -> nothing {
  let attrs = (open $env.NIX_ATTRS_JSON_FILE)
  # windows Nix spells the store dir and build dir with backslashes, which make and sh take as escapes
  let slash = (if $nu.os-info.name == "windows" { {|v| $v | str replace -a '\' '/' } } else { {|v| $v } })
  if $nu.os-info.name == "windows" {
    [NIX_BUILD_TOP TMP TEMP TMPDIR] | where { $in in $env } | each {|k| {$k: (do $slash ($env | get $k))} } | into record | load-env
  }
  # windows names compare without case: each attribute replaces an inherited OS or Path under the
  # inherited spelling, as one beside it would leave the recipe seeing either
  let names = ($env | columns)
  let spell = {|k| $names | where { ($in | str lowercase) == ($k | str lowercase) } | get -o 0 | default $k }
  $attrs | reject -o outputs args builder | transpose k v | update k {|e| do $spell $e.k } | update v {|e| do $slash (if ($e.v | describe) =~ '^list' { $e.v | str join " " } else { $e.v | into string }) } | transpose -rd | load-env
  load-env {out: (do $slash $attrs.outputs.out), JIG_LOG: $"($env.NIX_BUILD_TOP)/jig.log"}
  ^nu --no-config-file $recipe
  if ($env.JIG_LOG | path exists) {
    # tool<TAB>outcome<TAB>subject<TAB>ms, as builder/finish.nu cache-summary reads it
    let kinds = (open --raw $env.JIG_LOG | lines | each { split row "\t" | get 1 } | where $it != query | uniq -c)
    print -e $"== cache: ($kinds | each { $"($in.value)=($in.count)" } | str join ' ')"
  }
  if $nu.os-info.name != "windows" { ^chmod -R go-w $env.out }
}
