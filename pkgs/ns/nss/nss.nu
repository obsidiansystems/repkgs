use core.nu *

# coreconf finds NSPR through these, not pkg-config
export def --env nspr []: nothing -> nothing {
  let root = ((ctx).deps | where name == nspr | get 0.root)
  load-env {NSPR_INCLUDE_DIR: $"($root)/include/nspr", NSPR_LIB_DIR: $"($root)/lib", USE_SYSTEM_NSPR: "1"}
}

# dist/<platform>_OPT.OBJ/{lib,bin} and dist/public/nss, plus the nss.pc distributions write
export def install []: nothing -> nothing {
  let c = (ctx)
  let dist = $"($c.src)/dist"
  let obj = (ls $dist | where type == dir and name =~ '_OPT\.OBJ$' | get 0.name)
  mkdir $"($c.out)/lib/pkgconfig" $"($c.out)/include" $"($c.out)/bin"
  ^cp -r $"($dist)/public/nss" $"($c.out)/include/nss"
  for f in (ls $"($obj)/lib" | where name =~ '\.(so|chk)$' | get name) { ^cp $f $"($c.out)/lib/" }
  for b in [certutil pk12util modutil signtool] { if ($"($obj)/bin/($b)" | path exists) { ^cp $"($obj)/bin/($b)" $"($c.out)/bin/" } }
  let v = $c.spec.version
  $"prefix=${pcfiledir}/../..
libdir=${prefix}/lib
includedir=${prefix}/include/nss

Name: NSS
Description: Network Security Services
Version: ($v)
Requires: nspr >= 4.12
Libs: -L${libdir} -lssl3 -lsmime3 -lnss3 -lnssutil3
Cflags: -I${includedir}
" | save -f $"($c.out)/lib/pkgconfig/nss.pc"
}
