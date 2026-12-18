use core.nu *

# --with-external-tar's directory: every external's tarball under the name download.lst gives it,
# which is the fetched file's own past the store hash
export def tarballs []: nothing -> nothing {
  let dir = $"($env.NIX_BUILD_TOP)/tarballs"
  mkdir $dir
  for f in ($env.LO_EXTERNALS | from json) {
    ^ln -s $f $"($dir)/($f | path basename | str replace -r "^[0-9a-z]{32}-" "")"
  }
}

# make install runs the installer scripts for a distribution layout. The office is instdir as
# built, under lib/libreoffice like a distribution's
export def install []: nothing -> nothing {
  let c = (ctx)
  mkdir $"($c.out)/lib"
  ^cp -a $"($c.src)/instdir" $"($c.out)/lib/libreoffice"
}
