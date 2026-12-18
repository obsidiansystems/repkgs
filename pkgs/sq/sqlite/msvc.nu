use core.nu *

# the msvc ABI: sqlite3.dll and sqlite3.lib from the amalgamation, with the options the other
# platforms' configure --enable-all --enable-column-metadata gives, the shell against it, and the
# sqlite3.pc configure would write
export def build []: nothing -> nothing {
  let c = (ctx)
  cd $c.src
  let opts = [-DSQLITE_ENABLE_FTS4 -DSQLITE_ENABLE_FTS5 -DSQLITE_ENABLE_RTREE -DSQLITE_ENABLE_GEOPOLY
    -DSQLITE_ENABLE_MATH_FUNCTIONS -DSQLITE_ENABLE_SESSION -DSQLITE_ENABLE_PREUPDATE_HOOK
    -DSQLITE_ENABLE_DBSTAT_VTAB -DSQLITE_ENABLE_BYTECODE_VTAB -DSQLITE_ENABLE_DBPAGE_VTAB
    -DSQLITE_ENABLE_STMTVTAB -DSQLITE_ENABLE_COLUMN_METADATA -DSQLITE_THREADSAFE=1]
  x cc -O2 -DNDEBUG -fms-runtime-lib=dll ...$opts "-DSQLITE_API=__declspec(dllexport)" -shared -o sqlite3.dll sqlite3.c -Wl,-implib:sqlite3.lib
  x cc -O2 -DNDEBUG -fms-runtime-lib=dll ...$opts "-DSQLITE_API=__declspec(dllimport)" -o sqlite3.exe shell.c sqlite3.lib
  let o = $c.out
  mkdir $"($o)/bin" $"($o)/lib/pkgconfig" $"($o)/include"
  cp sqlite3.dll sqlite3.exe $"($o)/bin/"
  cp sqlite3.lib $"($o)/lib/"
  cp sqlite3.h sqlite3ext.h $"($o)/include/"
  [
    $"prefix=($o | str replace -a '\' '/')" "libdir=${prefix}/lib" "includedir=${prefix}/include" ""
    "Name: SQLite" "Description: SQL database engine" $"Version: ($c.spec.version)"
    "Libs: -L${libdir} -lsqlite3" "Cflags: -I${includedir}"
  ] | str join "\n" | save -f $"($o)/lib/pkgconfig/sqlite3.pc"
}
