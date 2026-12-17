// mkmsi: a per-machine Windows Installer package from directory trees, with Windows' own msi.dll
// (the database) and cabinet.dll (FCI, the embedded cabinet). No WiX, no msitools.
//
//   mkmsi -o out.msi --name N --version 1.2.3 --manufacturer M --upgrade-code {GUID}
//         --root ROOTPROP=Parent\Name    a directory property under a system folder property,
//                                        e.g. NIXROOT=CommonAppDataFolder\nix
//         --root-path C:\ProgramData\nix where it lands by default, for the MAX_PATH check
//         --tree REL=SRC ...             SRC's contents installed under [ROOTPROP]REL ("." for the root),
//                                        or SRC itself as [ROOTPROP]REL when it is a file
//         --path-append VALUE            appended to the machine PATH (formatted, e.g. [NIXROOT]bin)
//         --install-action CMDLINE       run deferred as SYSTEM after the files, on install
//         --uninstall-action CMDLINE     run deferred as SYSTEM before the files go, on uninstall
//         --skip-symlinks                leave symlinks out (an MSI cannot make them), else an error
//
// A file with the same contents as an earlier one (in sorted order) is stored once: a
// DuplicateFile row copies the earlier one at install. An administrative install (msiexec /a)
// leaves such copies out.
//
// Deterministic: files in sorted order, every GUID a hash of the upgrade code and what it names
// (the product and package codes also of every file's path and contents), cabinet and summary
// timestamps from $SOURCE_DATE_EPOCH.

#ifndef UNICODE
#define UNICODE
#endif
#ifndef _UNICODE
#define _UNICODE
#endif
#include <windows.h>
#include <bcrypt.h>
#include <fci.h>
#include <msi.h>
#include <msiquery.h>
#include <fcntl.h>
#include <io.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <wchar.h>

// summary information property ids (msidefs.h, which mingw-w64 lacks)
enum {
  SI_TITLE = 2,
  SI_SUBJECT = 3,
  SI_AUTHOR = 4,
  SI_TEMPLATE = 7,
  SI_REVNUMBER = 9,
  SI_CREATE_DTM = 12,
  SI_LASTSAVE_DTM = 13,
  SI_PAGECOUNT = 14,
  SI_WORDCOUNT = 15,
  SI_APPNAME = 18,
  SI_SECURITY = 19,
};

static void die(const char *fmt, ...) {
  va_list ap;
  va_start(ap, fmt);
  fputs("mkmsi: ", stderr);
  vfprintf(stderr, fmt, ap);
  fputc('\n', stderr);
  va_end(ap);
  exit(1);
}

static void *xmalloc(size_t n) {
  void *p = malloc(n ? n : 1);
  if (!p) die("out of memory");
  return p;
}

static void *xrealloc(void *p, size_t n) {
  p = realloc(p, n ? n : 1);
  if (!p) die("out of memory");
  return p;
}

static wchar_t *wdup(const wchar_t *s) {
  size_t n = wcslen(s) + 1;
  wchar_t *d = xmalloc(n * sizeof(wchar_t));
  memcpy(d, s, n * sizeof(wchar_t));
  return d;
}

static wchar_t *wcat3(const wchar_t *a, const wchar_t *b, const wchar_t *c) {
  size_t la = wcslen(a), lb = wcslen(b), lc = wcslen(c);
  wchar_t *d = xmalloc((la + lb + lc + 1) * sizeof(wchar_t));
  memcpy(d, a, la * sizeof(wchar_t));
  memcpy(d + la, b, lb * sizeof(wchar_t));
  memcpy(d + la + lb, c, (lc + 1) * sizeof(wchar_t));
  return d;
}

static char *utf8(const wchar_t *w) {
  int n = WideCharToMultiByte(CP_UTF8, 0, w, -1, NULL, 0, NULL, NULL);
  char *s = xmalloc(n);
  WideCharToMultiByte(CP_UTF8, 0, w, -1, s, n, NULL, NULL);
  return s;
}

static wchar_t *wide(const char *s) {
  int n = MultiByteToWideChar(CP_UTF8, 0, s, -1, NULL, 0);
  wchar_t *w = xmalloc(n * sizeof(wchar_t));
  MultiByteToWideChar(CP_UTF8, 0, s, -1, w, n);
  return w;
}

static void slashes(wchar_t *s) {
  for (; *s; s++)
    if (*s == L'/') *s = L'\\';
}

// ---- hashing: SHA-256 through bcrypt, for GUIDs ----

typedef struct {
  BCRYPT_ALG_HANDLE alg;
  BCRYPT_HASH_HANDLE h;
} sha;

static void sha_init(sha *s) {
  if (BCryptOpenAlgorithmProvider(&s->alg, BCRYPT_SHA256_ALGORITHM, NULL, 0) != 0 ||
      BCryptCreateHash(s->alg, &s->h, NULL, 0, NULL, 0, 0) != 0)
    die("bcrypt sha256");
}

static void sha_add(sha *s, const void *p, size_t n) {
  if (BCryptHashData(s->h, (PUCHAR)p, (ULONG)n, 0) != 0) die("bcrypt hash");
}

static void sha_addw(sha *s, const wchar_t *w) {
  sha_add(s, w, (wcslen(w) + 1) * sizeof(wchar_t));
}

static void sha_done(sha *s, unsigned char out[32]) {
  BCryptFinishHash(s->h, out, 32, 0);
  BCryptDestroyHash(s->h);
  BCryptCloseAlgorithmProvider(s->alg, 0);
}

// {XXXXXXXX-XXXX-XXXX-XXXX-XXXXXXXXXXXX}, uppercase, as MSI wants, version nibble 8 (RFC 9562's
// custom), from the first 16 bytes
static wchar_t *guid_of(const unsigned char d[32]) {
  unsigned char b[16];
  memcpy(b, d, 16);
  b[6] = (b[6] & 0x0f) | 0x80;
  b[8] = (b[8] & 0x3f) | 0x80;
  wchar_t *g = xmalloc(39 * sizeof(wchar_t));
  swprintf(g, 39, L"{%02X%02X%02X%02X-%02X%02X-%02X%02X-%02X%02X-%02X%02X%02X%02X%02X%02X}", b[0], b[1],
           b[2], b[3], b[4], b[5], b[6], b[7], b[8], b[9], b[10], b[11], b[12], b[13], b[14], b[15]);
  return g;
}

static wchar_t *upgrade_code;

static wchar_t *guid_for(const wchar_t *kind, const wchar_t *key) {
  sha s;
  unsigned char d[32];
  sha_init(&s);
  sha_addw(&s, L"mkmsi");
  sha_addw(&s, upgrade_code);
  sha_addw(&s, kind);
  sha_addw(&s, key);
  sha_done(&s, d);
  return guid_of(d);
}

// ---- the trees ----

typedef struct {
  wchar_t *rel;  // target path relative to the root, backslashes, "" for the root
  wchar_t *src;  // source path, files only
  wchar_t *key;  // Directory or File key
  wchar_t *name; // last component
  int parent;    // index into dirs
  int is_dir;
  int has_files; // dirs: holds files directly (else a CreateFolder keeps it)
  LONGLONG size;
  int dup;       // files: 1 + the index of the earlier file with the same contents, else 0
  unsigned char hash[32];
} entry;

static entry *dirs, *files;
static int ndirs, nfiles, capdirs, capfiles;

// directories by case-folded relative path: open addressing over indices into dirs
static int *dir_index;
static size_t dir_index_cap;

static size_t dir_hash(const wchar_t *s) {
  size_t h = 1469598103934665603ULL;
  for (; *s; s++) h = (h ^ towlower(*s)) * 1099511628211ULL;
  return h;
}

static void dir_index_put(int i) {
  size_t m = dir_index_cap - 1, h = dir_hash(dirs[i].rel) & m;
  while (dir_index[h] >= 0) h = (h + 1) & m;
  dir_index[h] = i;
}

static int add_dir(const wchar_t *rel, int parent) {
  if ((size_t)ndirs * 2 >= dir_index_cap) {
    free(dir_index);
    dir_index_cap = dir_index_cap ? dir_index_cap * 2 : 1024;
    dir_index = xmalloc(dir_index_cap * sizeof(int));
    for (size_t i = 0; i < dir_index_cap; i++) dir_index[i] = -1;
    for (int i = 0; i < ndirs; i++) dir_index_put(i);
  }
  size_t m = dir_index_cap - 1;
  for (size_t h = dir_hash(rel) & m; dir_index[h] >= 0; h = (h + 1) & m)
    if (_wcsicmp(dirs[dir_index[h]].rel, rel) == 0) return dir_index[h];
  if (ndirs == capdirs) dirs = xrealloc(dirs, (capdirs = capdirs * 2 + 64) * sizeof(entry));
  entry *e = &dirs[ndirs];
  memset(e, 0, sizeof *e);
  e->rel = wdup(rel);
  const wchar_t *slash = wcsrchr(rel, L'\\');
  e->name = wdup(slash ? slash + 1 : rel);
  e->parent = parent;
  e->is_dir = 1;
  dir_index_put(ndirs);
  return ndirs++;
}

// a directory below the root by relative path, creating its ancestors
static int dir_path(const wchar_t *rel) {
  if (!*rel) return 0;
  wchar_t *buf = wdup(rel);
  int cur = 0;
  for (wchar_t *p = buf;; p++) {
    if (*p == L'\\' || *p == 0) {
      wchar_t c = *p;
      *p = 0;
      cur = add_dir(buf, cur);
      if (!c) break;
      *p = c;
    }
  }
  free(buf);
  return cur;
}

static void add_file(wchar_t *src, wchar_t *rel, const wchar_t *name, int d, LONGLONG size) {
  if (nfiles == capfiles) files = xrealloc(files, (capfiles = capfiles * 2 + 256) * sizeof(entry));
  entry *e = &files[nfiles++];
  memset(e, 0, sizeof *e);
  e->rel = rel;
  e->src = src;
  e->name = wdup(name);
  e->parent = d;
  e->size = size;
  if (size > 0x7fffffffLL) die("%s: over 2 GiB", utf8(src));
  dirs[d].has_files = 1;
}

// --skip-symlinks: leave symlinks out, for the caller to make (an MSI cannot)
static int skip_symlinks;

static void walk(const wchar_t *src, const wchar_t *rel) {
  int d = dir_path(rel);
  wchar_t *pat = wcat3(src, L"\\", L"*");
  WIN32_FIND_DATAW fd;
  HANDLE h = FindFirstFileW(pat, &fd);
  free(pat);
  if (h == INVALID_HANDLE_VALUE) die("cannot list %s", utf8(src));
  do {
    if (!wcscmp(fd.cFileName, L".") || !wcscmp(fd.cFileName, L"..")) continue;
    wchar_t *s = wcat3(src, L"\\", fd.cFileName);
    wchar_t *r = *rel ? wcat3(rel, L"\\", fd.cFileName) : wdup(fd.cFileName);
    if (fd.dwFileAttributes & FILE_ATTRIBUTE_REPARSE_POINT) {
      if (!skip_symlinks) die("%s: a symlink or reparse point, which an MSI cannot install", utf8(s));
      free(s);
      free(r);
      continue;
    }
    if (fd.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) {
      walk(s, r);
      free(s);
    } else {
      add_file(s, r, fd.cFileName, d, ((LONGLONG)fd.nFileSizeHigh << 32) | fd.nFileSizeLow);
      continue;
    }
    free(r);
  } while (FindNextFileW(h, &fd));
  FindClose(h);
}

static int cmp_rel(const void *a, const void *b) {
  return wcscmp(((const entry *)a)->rel, ((const entry *)b)->rel);
}

// ---- MSI helpers ----

static MSIHANDLE db;

static void check(UINT r, const char *what) {
  if (r != ERROR_SUCCESS) {
    MSIHANDLE e = MsiGetLastErrorRecord();
    wchar_t buf[1024] = L"";
    DWORD n = 1024;
    if (e) MsiFormatRecordW(0, e, buf, &n);
    die("%s: error %u %s", what, r, utf8(buf));
  }
}

static void sql(const wchar_t *q) {
  MSIHANDLE v;
  check(MsiDatabaseOpenViewW(db, q, &v), utf8(q));
  check(MsiViewExecute(v, 0), utf8(q));
  MsiViewClose(v);
  MsiCloseHandle(v);
}

// INSERT with a record: fields are strings, NULL for a null, or num(123) (a \001 prefix) for an integer
// MSI SQL wants the columns named: the table's own, in order
// one INSERT view per table, kept open and executed once per row
static struct {
  const wchar_t *table;
  MSIHANDLE view;
} views[32];
static int nviews;

static MSIHANDLE insert_view(const wchar_t *table, int n) {
  for (int i = 0; i < nviews; i++)
    if (!wcscmp(views[i].table, table)) return views[i].view;
  if (nviews == 32) die("too many tables");
  wchar_t q[1024];
  int k = swprintf(q, 1024, L"SELECT * FROM `%ls`", table);
  MSIHANDLE cv, names;
  check(MsiDatabaseOpenViewW(db, q, &cv), "select view");
  check(MsiViewGetColumnInfo(cv, MSICOLINFO_NAMES, &names), "column names");
  if ((int)MsiRecordGetFieldCount(names) != n) die("%s: %d values for %u columns", utf8(table), n, MsiRecordGetFieldCount(names));
  k = swprintf(q, 1024, L"INSERT INTO `%ls` (", table);
  for (int i = 1; i <= n; i++) {
    wchar_t col[80];
    DWORD cl = 80;
    check(MsiRecordGetStringW(names, i, col, &cl), "column name");
    k += swprintf(q + k, 1024 - k, i > 1 ? L", `%ls`" : L"`%ls`", col);
  }
  MsiCloseHandle(names);
  MsiCloseHandle(cv);
  k += swprintf(q + k, 1024 - k, L") VALUES (");
  for (int i = 0; i < n; i++) k += swprintf(q + k, 1024 - k, i ? L", ?" : L"?");
  swprintf(q + k, 1024 - k, L")");
  MSIHANDLE v;
  check(MsiDatabaseOpenViewW(db, q, &v), "insert view");
  views[nviews].table = table;
  views[nviews].view = v;
  nviews++;
  return v;
}

static void close_views(void) {
  for (int i = 0; i < nviews; i++) MsiCloseHandle(views[i].view);
  nviews = 0;
}

static void insert(const wchar_t *table, int n, ...) {
  MSIHANDLE v = insert_view(table, n);
  MSIHANDLE rec = MsiCreateRecord(n);
  va_list ap;
  va_start(ap, n);
  for (int i = 1; i <= n; i++) {
    const wchar_t *f = va_arg(ap, const wchar_t *);
    if (f && f[0] == 1) check(MsiRecordSetInteger(rec, i, _wtoi(f + 1)), "record int");
    else if (f) check(MsiRecordSetStringW(rec, i, f), "record string");
  }
  va_end(ap);
  UINT r = MsiViewExecute(v, rec);
  if (r != ERROR_SUCCESS) die("insert into %s failed (%u)", utf8(table), r);
  MsiViewClose(v);
  MsiCloseHandle(rec);
}

static wchar_t *num(LONGLONG n) {
  wchar_t *s = xmalloc(24 * sizeof(wchar_t));
  swprintf(s, 24, L"\001%lld", n);
  return s;
}

// short names: MSI wants a valid 8.3 name before the long one; a unique base36 counter works
// (msiexec installs under the long names unless SHORTFILENAMES is set)
static wchar_t *short_long(const wchar_t *name) {
  static unsigned counter;
  unsigned c = ++counter;
  wchar_t sh[16];
  int k = 0;
  sh[k++] = L'm';
  do {
    sh[k++] = L"0123456789abcdefghijklmnopqrstuvwxyz"[c % 36];
    c /= 36;
  } while (c);
  sh[k] = 0;
  return wcat3(sh, L"|", name);
}

// ---- the cabinet (FCI) ----

static USHORT dos_date, dos_time;

static FNFCIALLOC(fci_alloc) { return malloc(cb); }
static FNFCIFREE(fci_free) { free(memory); }
static FNFCIOPEN(fci_open) {
  wchar_t *w = wide(pszFile);
  int fd = _wopen(w, oflag | _O_BINARY, pmode);
  free(w);
  if (fd < 0) *err = errno;
  return fd;
}
static FNFCIREAD(fci_read) {
  int r = _read((int)hf, memory, cb);
  if (r < 0) *err = errno;
  return r;
}
static FNFCIWRITE(fci_write) {
  int r = _write((int)hf, memory, cb);
  if (r < 0) *err = errno;
  return r;
}
static FNFCICLOSE(fci_close) { return _close((int)hf); }
static FNFCISEEK(fci_seek) { return _lseek((int)hf, dist, seektype); }
static FNFCIDELETE(fci_delete) {
  wchar_t *w = wide(pszFile);
  int r = _wremove(w);
  free(w);
  return r;
}
static FNFCIFILEPLACED(fci_placed) { return 0; }
static FNFCIGETTEMPFILE(fci_temp) {
  static int n;
  char dir[MAX_PATH];
  DWORD k = GetTempPathA(MAX_PATH, dir);
  if (!k) return FALSE;
  _snprintf(pszTempName, cbTempName, "%smkmsi-%lu-%d.tmp", dir, GetCurrentProcessId(), n++);
  return TRUE;
}
static FNFCIGETNEXTCABINET(fci_next) { return FALSE; }
static FNFCISTATUS(fci_status) { return 0; }
static FNFCIGETOPENINFO(fci_openinfo) {
  *pdate = dos_date;
  *ptime = dos_time;
  *pattribs = 0;
  return fci_open(pszName, _O_RDONLY, 0, err, pv);
}

static void build_cab(const char *cab_path) {
  CCAB ccab;
  memset(&ccab, 0, sizeof ccab);
  ccab.cb = 0x7fffffff;
  // folders of at most 256 MiB: a cabinet folder holds at most 65535 blocks
  ccab.cbFolderThresh = 0x10000000;
  const char *slash = strrchr(cab_path, '\\');
  size_t dl = slash ? (size_t)(slash - cab_path + 1) : 0;
  memcpy(ccab.szCabPath, cab_path, dl);
  strcpy(ccab.szCab, cab_path + dl);
  ERF erf;
  HFCI fci = FCICreate(&erf, fci_placed, fci_alloc, fci_free, fci_open, fci_read, fci_write, fci_close,
                       fci_seek, fci_delete, fci_temp, &ccab, NULL);
  if (!fci) die("FCICreate: %d", erf.erfOper);
  LONGLONG total = 0;
  for (int i = 0; i < nfiles; i++) {
    if (files[i].dup) continue;
    total += files[i].size;
    char *src = utf8(files[i].src), *key = utf8(files[i].key);
    // LZX with a 2 MiB window: compresses executables far better than MSZIP
    if (!FCIAddFile(fci, src, key, FALSE, fci_next, fci_status, fci_openinfo, TCOMPfromLZXWindow(21)))
      die("FCIAddFile %s: %d", src, erf.erfOper);
    free(src);
    free(key);
  }
  if (!FCIFlushCabinet(fci, FALSE, fci_next, fci_status)) die("FCIFlushCabinet: %d", erf.erfOper);
  FCIDestroy(fci);
  fprintf(stderr, "mkmsi: %d files, %lld bytes, into %s\n", nfiles, total, cab_path);
}

// msi.dll stamps the compound file's root storage with the time it was written: zero it, as
// storages created by IStorage are (header 0x1e: sector shift, 0x30: first directory sector; the
// root is the first directory entry, its creation and modification times at 100 and 108)
static void zero_root_times(const wchar_t *path) {
  FILE *f = _wfopen(path, L"r+b");
  if (!f) die("cannot reopen %s", utf8(path));
  unsigned char h[512];
  if (fread(h, 1, sizeof h, f) != sizeof h) die("short compound file");
  unsigned shift = h[0x1e] | h[0x1f] << 8;
  unsigned long dir = h[0x30] | h[0x31] << 8 | h[0x32] << 16 | (unsigned long)h[0x33] << 24;
  static const unsigned char zero[16];
  if (_fseeki64(f, ((long long)dir + 1) << shift, SEEK_SET) != 0) die("seek");
  unsigned char name[2];
  if (fread(name, 1, 2, f) != 2 || name[0] != 'R') die("no root entry where expected");
  if (_fseeki64(f, (((long long)dir + 1) << shift) + 100, SEEK_SET) != 0 || fwrite(zero, 1, 16, f) != 16)
    die("cannot write the root entry");
  fclose(f);
}

// ---- main ----

static wchar_t *need(wchar_t *v, const char *what) {
  if (!v) die("%s is required", what);
  return v;
}

int wmain(int argc, wchar_t **argv) {
  wchar_t *out = NULL, *name = NULL, *version = NULL, *manufacturer = NULL, *root = NULL,
          *root_path = NULL, *path_append = NULL, *install_action = NULL, *uninstall_action = NULL;
  wchar_t **trees = xmalloc(argc * sizeof(wchar_t *));
  int ntrees = 0;
  for (int i = 1; i < argc; i++) {
    wchar_t *a = argv[i];
    if (!wcscmp(a, L"--skip-symlinks")) {
      skip_symlinks = 1;
      continue;
    }
    if (i + 1 >= argc) die("%s wants a value", utf8(a));
    wchar_t *v = argv[++i];
    if (!wcscmp(a, L"-o")) out = v;
    else if (!wcscmp(a, L"--name")) name = v;
    else if (!wcscmp(a, L"--version")) version = v;
    else if (!wcscmp(a, L"--manufacturer")) manufacturer = v;
    else if (!wcscmp(a, L"--upgrade-code")) upgrade_code = v;
    else if (!wcscmp(a, L"--root")) root = v;
    else if (!wcscmp(a, L"--root-path")) root_path = v;
    else if (!wcscmp(a, L"--tree")) trees[ntrees++] = v;
    else if (!wcscmp(a, L"--path-append")) path_append = v;
    else if (!wcscmp(a, L"--install-action")) install_action = v;
    else if (!wcscmp(a, L"--uninstall-action")) uninstall_action = v;
    else die("unknown option %s", utf8(a));
  }
  need(out, "-o");
  slashes(out);
  need(name, "--name");
  need(version, "--version");
  need(manufacturer, "--manufacturer");
  need(upgrade_code, "--upgrade-code");
  need(root, "--root");
  need(root_path, "--root-path");

  // --root PROP=Parent\Name
  wchar_t *eq = wcschr(root, L'=');
  wchar_t *bs = eq ? wcschr(eq, L'\\') : NULL;
  if (!eq || !bs) die("--root wants PROP=ParentFolder\\Name");
  *eq = 0;
  *bs = 0;
  wchar_t *root_prop = root, *root_parent = eq + 1, *root_name = bs + 1;

  // the timestamp every file and the summary carry
  const char *sde = getenv("SOURCE_DATE_EPOCH");
  LONGLONG epoch = sde ? _atoi64(sde) : 315532800; // 1980-01-01, the earliest a cabinet can say
  if (epoch < 315532800) epoch = 315532800;
  ULARGE_INTEGER ft_u;
  ft_u.QuadPart = (ULONGLONG)(epoch + 11644473600LL) * 10000000ULL;
  FILETIME ft = {ft_u.LowPart, ft_u.HighPart};
  FileTimeToDosDateTime(&ft, &dos_date, &dos_time);

  // the root is dirs[0]
  add_dir(L"", -1);
  for (int t = 0; t < ntrees; t++) {
    wchar_t *spec = wdup(trees[t]);
    wchar_t *e = wcschr(spec, L'=');
    if (!e) die("--tree wants REL=SRC");
    *e = 0;
    wchar_t *rel = spec, *src = e + 1;
    slashes(rel);
    slashes(src);
    if (!wcscmp(rel, L".")) rel[0] = 0;
    WIN32_FILE_ATTRIBUTE_DATA a;
    if (!GetFileAttributesExW(src, GetFileExInfoStandard, &a)) die("cannot stat %s", utf8(src));
    if (a.dwFileAttributes & FILE_ATTRIBUTE_REPARSE_POINT) die("%s: a symlink or reparse point", utf8(src));
    if (a.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) {
      walk(src, rel);
    } else {
      // a single file (a store path can be one): REL names the file itself
      if (!*rel) die("--tree .=FILE: a file needs a name");
      wchar_t *slash = wcsrchr(rel, L'\\');
      wchar_t *parent = wdup(rel);
      if (slash) parent[slash - rel] = 0;
      else parent[0] = 0;
      add_file(wdup(src), wdup(rel), slash ? slash + 1 : rel, dir_path(parent),
               ((LONGLONG)a.nFileSizeHigh << 32) | a.nFileSizeLow);
    }
  }
  qsort(files, nfiles, sizeof(entry), cmp_rel);
  fprintf(stderr, "mkmsi: %d directories, %d files\n", ndirs, nfiles);

  // keys, and the longest path the install makes
  size_t rp = wcslen(root_path);
  int sep = rp && root_path[rp - 1] != L'\\';
  size_t longest = 0;
  const wchar_t *longest_rel = L"";
  dirs[0].key = root_prop;
  for (int i = 1; i < ndirs; i++) {
    dirs[i].key = xmalloc(16 * sizeof(wchar_t));
    swprintf(dirs[i].key, 16, L"d%d", i);
  }
  for (int i = 0; i < nfiles; i++) {
    files[i].key = xmalloc(16 * sizeof(wchar_t));
    swprintf(files[i].key, 16, L"f%d", i + 1);
    size_t l = rp + sep + wcslen(files[i].rel);
    if (l > longest) longest = l, longest_rel = files[i].rel;
  }
  fprintf(stderr, "mkmsi: longest path %zu characters: %s%s%s\n", longest, utf8(root_path), sep ? "\\" : "",
          utf8(longest_rel));
  // MAX_PATH counts the terminating NUL; Windows Installer does not do long paths
  if (longest >= MAX_PATH) die("a path is over MAX_PATH");

  // product and package codes: of the version and every file's path and contents
  sha s;
  unsigned char d[32];
  sha_init(&s);
  sha_addw(&s, version);
  for (int i = 0; i < nfiles; i++) {
    sha_addw(&s, files[i].rel);
    HANDLE h = CreateFileW(files[i].src, GENERIC_READ, FILE_SHARE_READ, NULL, OPEN_EXISTING, 0, NULL);
    if (h == INVALID_HANDLE_VALUE) die("cannot open %s", utf8(files[i].src));
    static unsigned char buf[1 << 16];
    DWORD n;
    sha fs;
    sha_init(&fs);
    while (ReadFile(h, buf, sizeof buf, &n, NULL) && n) {
      sha_add(&s, buf, n);
      sha_add(&fs, buf, n);
    }
    CloseHandle(h);
    sha_done(&fs, files[i].hash);
    // the same contents as an earlier file: a copy of that one
    for (int j = 0; j < i && !files[i].dup; j++)
      if (!files[j].dup && files[j].size == files[i].size && files[i].size > 0 &&
          !memcmp(files[j].hash, files[i].hash, 32))
        files[i].dup = j + 1;
  }
  int ndups = 0;
  for (int i = 0; i < nfiles; i++) ndups += files[i].dup != 0;
  if (ndups) fprintf(stderr, "mkmsi: %d files are copies of others\n", ndups);
  for (int i = 0; i < ndirs; i++) sha_addw(&s, dirs[i].rel);
  sha_done(&s, d);
  wchar_t content[65];
  for (int i = 0; i < 32; i++) swprintf(content + 2 * i, 3, L"%02x", d[i]);
  wchar_t *product_code = guid_for(L"product", content);
  wchar_t *package_code = guid_for(L"package", content);

  DeleteFileW(out);
  check(MsiOpenDatabaseW(out, MSIDBOPEN_CREATE, &db), "MsiOpenDatabase");

  sql(L"CREATE TABLE `Property` (`Property` CHAR(72) NOT NULL, `Value` LONGCHAR NOT NULL LOCALIZABLE "
      L"PRIMARY KEY `Property`)");
  sql(L"CREATE TABLE `Directory` (`Directory` CHAR(72) NOT NULL, `Directory_Parent` CHAR(72), "
      L"`DefaultDir` CHAR(255) NOT NULL LOCALIZABLE PRIMARY KEY `Directory`)");
  sql(L"CREATE TABLE `Component` (`Component` CHAR(72) NOT NULL, `ComponentId` CHAR(38), `Directory_` "
      L"CHAR(72) NOT NULL, `Attributes` SHORT NOT NULL, `Condition` CHAR(255), `KeyPath` CHAR(72) "
      L"PRIMARY KEY `Component`)");
  sql(L"CREATE TABLE `File` (`File` CHAR(72) NOT NULL, `Component_` CHAR(72) NOT NULL, `FileName` "
      L"CHAR(255) NOT NULL LOCALIZABLE, `FileSize` LONG NOT NULL, `Version` CHAR(72), `Language` "
      L"CHAR(20), `Attributes` SHORT, `Sequence` LONG NOT NULL PRIMARY KEY `File`)");
  sql(L"CREATE TABLE `Feature` (`Feature` CHAR(38) NOT NULL, `Feature_Parent` CHAR(38), `Title` "
      L"CHAR(64) LOCALIZABLE, `Description` CHAR(255) LOCALIZABLE, `Display` SHORT, `Level` SHORT NOT "
      L"NULL, `Directory_` CHAR(72), `Attributes` SHORT NOT NULL PRIMARY KEY `Feature`)");
  sql(L"CREATE TABLE `FeatureComponents` (`Feature_` CHAR(38) NOT NULL, `Component_` CHAR(72) NOT NULL "
      L"PRIMARY KEY `Feature_`, `Component_`)");
  sql(L"CREATE TABLE `Media` (`DiskId` SHORT NOT NULL, `LastSequence` LONG NOT NULL, `DiskPrompt` "
      L"CHAR(64) LOCALIZABLE, `Cabinet` CHAR(255), `VolumeLabel` CHAR(32), `Source` CHAR(72) PRIMARY "
      L"KEY `DiskId`)");
  sql(L"CREATE TABLE `DuplicateFile` (`FileKey` CHAR(72) NOT NULL, `Component_` CHAR(72) NOT NULL, "
      L"`File_` CHAR(72) NOT NULL, `DestName` CHAR(255) LOCALIZABLE, `DestFolder` CHAR(72) PRIMARY KEY "
      L"`FileKey`)");
  sql(L"CREATE TABLE `CreateFolder` (`Directory_` CHAR(72) NOT NULL, `Component_` CHAR(72) NOT NULL "
      L"PRIMARY KEY `Directory_`, `Component_`)");
  sql(L"CREATE TABLE `Environment` (`Environment` CHAR(72) NOT NULL, `Name` CHAR(255) NOT NULL "
      L"LOCALIZABLE, `Value` CHAR(255) LOCALIZABLE, `Component_` CHAR(72) NOT NULL PRIMARY KEY "
      L"`Environment`)");
  sql(L"CREATE TABLE `CustomAction` (`Action` CHAR(72) NOT NULL, `Type` SHORT NOT NULL, `Source` "
      L"CHAR(72), `Target` CHAR(255), `ExtendedType` LONG PRIMARY KEY `Action`)");
  sql(L"CREATE TABLE `Upgrade` (`UpgradeCode` CHAR(38) NOT NULL, `VersionMin` CHAR(20), `VersionMax` "
      L"CHAR(20), `Language` CHAR(255), `Attributes` LONG NOT NULL, `Remove` CHAR(255), "
      L"`ActionProperty` CHAR(72) NOT NULL PRIMARY KEY `UpgradeCode`, `VersionMin`, `VersionMax`, "
      L"`Language`, `Attributes`)");
  const wchar_t *seqs[] = {L"InstallExecuteSequence", L"InstallUISequence", L"AdminExecuteSequence",
                           L"AdminUISequence"};
  for (int i = 0; i < 4; i++) {
    wchar_t q[256];
    swprintf(q, 256,
             L"CREATE TABLE `%ls` (`Action` CHAR(72) NOT NULL, `Condition` CHAR(255), `Sequence` SHORT "
             L"PRIMARY KEY `Action`)",
             seqs[i]);
    sql(q);
  }

  // properties. UPGRADEFOUND: an earlier build under the same upgrade code, which
  // RemoveExistingProducts uninstalls first (a major upgrade, every build a new product)
  insert(L"Property", 2, L"ProductCode", product_code);
  insert(L"Property", 2, L"ProductName", name);
  insert(L"Property", 2, L"ProductVersion", version);
  insert(L"Property", 2, L"Manufacturer", manufacturer);
  insert(L"Property", 2, L"ProductLanguage", L"1033");
  insert(L"Property", 2, L"UpgradeCode", upgrade_code);
  insert(L"Property", 2, L"ALLUSERS", L"1");
  insert(L"Property", 2, L"ARPNOMODIFY", L"1");
  insert(L"Property", 2, L"ARPNOREPAIR", L"1");
  insert(L"Property", 2, L"SecureCustomProperties", L"UPGRADEFOUND");
  insert(L"Upgrade", 7, upgrade_code, NULL, version, NULL, L"\001512", NULL, L"UPGRADEFOUND");

  // directories: TARGETDIR, the system folder, the root, then the trees
  insert(L"Directory", 3, L"TARGETDIR", NULL, L"SourceDir");
  insert(L"Directory", 3, root_parent, L"TARGETDIR", L".");
  insert(L"Directory", 3, root_prop, root_parent, root_name);
  for (int i = 1; i < ndirs; i++)
    insert(L"Directory", 3, dirs[i].key, dirs[dirs[i].parent].key, short_long(dirs[i].name));

  insert(L"Feature", 8, L"Main", NULL, name, NULL, L"\0011", L"\0011", root_prop, L"\0010");

  // components: one per file (its key path), one per directory with no files of its own
  // (CreateFolder: Nix hashes empty directories too). 256: 64-bit
  int seq = 0;
  for (int i = 0; i < nfiles; i++) {
    entry *f = &files[i];
    wchar_t comp[24];
    if (f->dup) {
      // installed and removed with the original's component
      entry *o = &files[f->dup - 1];
      swprintf(comp, 24, L"c%ls", o->key);
      insert(L"DuplicateFile", 5, f->key, comp, o->key, short_long(f->name), dirs[f->parent].key);
      continue;
    }
    swprintf(comp, 24, L"c%ls", f->key);
    insert(L"Component", 6, comp, guid_for(L"file", f->rel), dirs[f->parent].key, L"\001256", NULL, f->key);
    insert(L"FeatureComponents", 2, L"Main", comp);
    insert(L"File", 8, f->key, comp, short_long(f->name), num(f->size), NULL, NULL, L"\0010", num(++seq));
  }
  for (int i = 1; i < ndirs; i++) {
    if (dirs[i].has_files) continue;
    wchar_t comp[24];
    swprintf(comp, 24, L"c%ls", dirs[i].key);
    insert(L"Component", 6, comp, guid_for(L"dir", dirs[i].rel), dirs[i].key, L"\001256", NULL, NULL);
    insert(L"FeatureComponents", 2, L"Main", comp);
    insert(L"CreateFolder", 2, dirs[i].key, comp);
  }
  if (path_append) {
    // =-*: set on install, remove on uninstall, system variable; [~]; appends to what is there
    insert(L"Component", 6, L"cPath", guid_for(L"env", L"PATH"), root_prop, L"\001256", NULL, NULL);
    insert(L"FeatureComponents", 2, L"Main", L"cPath");
    insert(L"Environment", 4, L"PathAppend", L"=-*PATH", wcat3(L"[~];", path_append, L""), L"cPath");
  }
  insert(L"Media", 6, L"\0011", num(seq), NULL, L"#payload.cab", NULL, NULL);

  // custom actions: 34 (an exe, Source the working directory, Target the command line) + 0x400
  // (deferred) + 0x800 (as SYSTEM, not the user): exit status checked, a failure rolls back
  if (install_action) insert(L"CustomAction", 5, L"PostInstall", L"\0013106", root_prop, install_action, NULL);
  if (uninstall_action)
    insert(L"CustomAction", 5, L"PreUninstall", L"\0013106", root_prop, uninstall_action, NULL);

  struct {
    const wchar_t *a, *cond;
    int seq;
  } ie[] = {
      {L"FindRelatedProducts", NULL, 25},
      {L"CostInitialize", NULL, 800},
      {L"FileCost", NULL, 900},
      {L"CostFinalize", NULL, 1000},
      {L"InstallValidate", NULL, 1400},
      {L"InstallInitialize", NULL, 1500},
      {L"RemoveExistingProducts", NULL, 1510},
      {L"ProcessComponents", NULL, 1600},
      {L"UnpublishFeatures", NULL, 1800},
      {L"PreUninstall", L"REMOVE~=\"ALL\"", 3400},
      {L"RemoveEnvironmentStrings", NULL, 3450},
      {L"RemoveDuplicateFiles", NULL, 3480},
      {L"RemoveFiles", NULL, 3500},
      {L"RemoveFolders", NULL, 3600},
      {L"CreateFolders", NULL, 3700},
      {L"InstallFiles", NULL, 4000},
      {L"DuplicateFiles", NULL, 4210},
      {L"WriteEnvironmentStrings", NULL, 5200},
      {L"RegisterUser", NULL, 6000},
      {L"RegisterProduct", NULL, 6100},
      {L"PublishFeatures", NULL, 6300},
      {L"PublishProduct", NULL, 6400},
      {L"PostInstall", L"NOT REMOVE", 6500},
      {L"InstallFinalize", NULL, 6600},
  };
  for (size_t i = 0; i < sizeof ie / sizeof *ie; i++) {
    if (!wcscmp(ie[i].a, L"PreUninstall") && !uninstall_action) continue;
    if (!wcscmp(ie[i].a, L"PostInstall") && !install_action) continue;
    if (!wcscmp(ie[i].a, L"RemoveEnvironmentStrings") && !path_append) continue;
    if (!wcscmp(ie[i].a, L"WriteEnvironmentStrings") && !path_append) continue;
    if (!wcscmp(ie[i].a, L"RemoveDuplicateFiles") && !ndups) continue;
    if (!wcscmp(ie[i].a, L"DuplicateFiles") && !ndups) continue;
    insert(L"InstallExecuteSequence", 3, ie[i].a, ie[i].cond, num(ie[i].seq));
  }
  const wchar_t *ui[] = {L"FindRelatedProducts", L"CostInitialize", L"FileCost", L"CostFinalize",
                         L"ExecuteAction"};
  int uis[] = {25, 800, 900, 1000, 1300};
  for (int i = 0; i < 5; i++) insert(L"InstallUISequence", 3, ui[i], NULL, num(uis[i]));
  for (int i = 1; i < 5; i++) insert(L"AdminUISequence", 3, ui[i], NULL, num(uis[i]));
  const wchar_t *ae[] = {L"CostInitialize",    L"FileCost",            L"CostFinalize",
                         L"InstallValidate",   L"InstallInitialize",   L"InstallAdminPackage",
                         L"InstallFiles",      L"InstallFinalize"};
  int aes[] = {800, 900, 1000, 1400, 1500, 3900, 4000, 6600};
  for (int i = 0; i < 8; i++) insert(L"AdminExecuteSequence", 3, ae[i], NULL, num(aes[i]));

  // the cabinet, next to the output while it is made, then a stream of the database
  wchar_t *cabw = wcat3(out, L".cab", L"");
  char *cab = utf8(cabw);
  build_cab(cab);
  {
    MSIHANDLE rec = MsiCreateRecord(2);
    check(MsiRecordSetStringW(rec, 1, L"payload.cab"), "stream name");
    check(MsiRecordSetStreamW(rec, 2, cabw), "MsiRecordSetStream");
    MSIHANDLE v;
    check(MsiDatabaseOpenViewW(db, L"INSERT INTO `_Streams` (`Name`, `Data`) VALUES (?, ?)", &v),
          "streams view");
    check(MsiViewExecute(v, rec), "insert stream");
    MsiViewClose(v);
    MsiCloseHandle(v);
    MsiCloseHandle(rec);
  }

  // summary information
  MSIHANDLE si;
  check(MsiGetSummaryInformationW(db, NULL, 20, &si), "summary");
  check(MsiSummaryInfoSetPropertyW(si, SI_TITLE, VT_LPSTR, 0, NULL, L"Installation Database"), "title");
  check(MsiSummaryInfoSetPropertyW(si, SI_SUBJECT, VT_LPSTR, 0, NULL, name), "subject");
  check(MsiSummaryInfoSetPropertyW(si, SI_AUTHOR, VT_LPSTR, 0, NULL, manufacturer), "author");
  check(MsiSummaryInfoSetPropertyW(si, SI_TEMPLATE, VT_LPSTR, 0, NULL, L"x64;1033"), "template");
  check(MsiSummaryInfoSetPropertyW(si, SI_REVNUMBER, VT_LPSTR, 0, NULL, package_code), "revnumber");
  check(MsiSummaryInfoSetPropertyW(si, SI_CREATE_DTM, VT_FILETIME, 0, &ft, NULL), "create time");
  check(MsiSummaryInfoSetPropertyW(si, SI_LASTSAVE_DTM, VT_FILETIME, 0, &ft, NULL), "save time");
  // schema 500: Windows Installer 5, needed for x64 and LONG sequence numbers
  check(MsiSummaryInfoSetPropertyW(si, SI_PAGECOUNT, VT_I4, 500, NULL, NULL), "pagecount");
  // 2: compressed, long file names
  check(MsiSummaryInfoSetPropertyW(si, SI_WORDCOUNT, VT_I4, 2, NULL, NULL), "wordcount");
  check(MsiSummaryInfoSetPropertyW(si, SI_APPNAME, VT_LPSTR, 0, NULL, L"mkmsi"), "appname");
  check(MsiSummaryInfoSetPropertyW(si, SI_SECURITY, VT_I4, 2, NULL, NULL), "security");
  check(MsiSummaryInfoPersist(si), "summary persist");
  MsiCloseHandle(si);

  close_views();
  check(MsiDatabaseCommit(db), "commit");
  MsiCloseHandle(db);
  zero_root_times(out);
  DeleteFileW(cabw);
  return 0;
}
