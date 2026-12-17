use core.nu *

# what the projects read from Visual Studio's solution: their OutDir is $(SolutionDir)$(Platform)\..
export def --env properties []: nothing -> nothing {
  let c = (ctx)
  let props = {Configuration: Release, Platform: x64, SolutionDir: $"($c.src)/"}
  $env.PKGS_CTX = ($c | upsert spec.vcxproj.properties ($props | merge $c.spec.vcxproj.properties))
}
