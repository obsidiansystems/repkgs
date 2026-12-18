// TOOL (clang-cl or lld-link) with the Unix spellings of libraries that build files and pkg-config
// leave on its command line turned into the MSVC ones: -l<name> becomes <name>.lib, -L<dir>
// becomes /libpath:<dir>, which clang-cl only takes after /link, so there it moves to the end, as
// does a /libpath: already in that spelling (pkg-config --msvc-syntax).
// LibreOffice's configure and the *_LIBS it records use them throughout (AC_CHECK_LIB).
#include <stdlib.h>
#include <string.h>
#include <wchar.h>
#include <windows.h>
#include <shellapi.h>

#pragma comment(lib, "shell32")

// -l<name>, not one of the linker's own options that start so (-lib, -link, -libpath:…)
static int is_l(const wchar_t *a) {
  return a[0] == L'-' && a[1] == L'l' && a[2] && wcscmp(a, L"-lib") && wcscmp(a, L"-link") && !wcschr(a, L':');
}

// /libpath:<dir> (or -libpath:), which the cl driver would take for an input file
static int is_libpath(const wchar_t *a) {
  return (a[0] == L'/' || a[0] == L'-') && !_wcsnicmp(a + 1, L"libpath:", 8);
}

// -L<dir>, a path rather than an option such as clang-cl's -LD or the linker's -LIBPATH:
static int is_L(const wchar_t *a) {
  return a[0] == L'-' && a[1] == L'L' && !is_libpath(a) && (wcschr(a, L'/') || wcschr(a, L'\\'));
}

static wchar_t cmd[32768];
static size_t len;

static int put(const wchar_t *s) {
  size_t n = wcslen(s);
  if (len + n + 1 >= sizeof cmd / sizeof *cmd) return 0;
  wmemcpy(cmd + len, s, n);
  len += n;
  cmd[len] = 0;
  return 1;
}

// one argument, quoted as CommandLineToArgvW reads it back
static int arg(const wchar_t *a) {
  if (len && !put(L" ")) return 0;
  if (*a && !wcspbrk(a, L" \t\"")) return put(a);
  if (!put(L"\"")) return 0;
  for (const wchar_t *p = a;; p++) {
    size_t bs = 0;
    while (*p == L'\\') { bs++; p++; }
    // backslashes are literal unless a quote (or the closing one) follows: then doubled
    size_t times = (*p == L'"' || !*p) ? 2 * bs : bs;
    for (size_t i = 0; i < times; i++) if (!put(L"\\")) return 0;
    if (!*p) break;
    if (*p == L'"' && !put(L"\\")) return 0;
    wchar_t c[2] = {*p, 0};
    if (!put(c)) return 0;
  }
  return put(L"\"");
}

static int lib(const wchar_t *name) {
  wchar_t buf[1024];
  if (_snwprintf(buf, 1024, L"%ls.lib", name) < 0) return 0;
  return arg(buf);
}

static int libpath(const wchar_t *dir) {
  wchar_t buf[2048];
  if (_snwprintf(buf, 2048, L"/libpath:%ls", dir) < 0) return 0;
  return arg(buf);
}

int main(void) {
  int argc;
  wchar_t **argv = CommandLineToArgvW(GetCommandLineW(), &argc);
  if (!argv) return 1;
  const wchar_t *tool = L"" TOOL;
  // clang-cl: whether the arguments so far went to the linker already (/link)
  int linking = !CL_DRIVER;
  const wchar_t **dirs = calloc(argc, sizeof *dirs);
  int ndirs = 0;
  if (!dirs || !arg(tool)) return 1;
  for (int i = 1; i < argc; i++) {
    const wchar_t *a = argv[i];
    if (CL_DRIVER && (!wcscmp(a, L"/link") || !wcscmp(a, L"-link"))) linking = 1;
    if (is_l(a)) {
      if (!lib(a + 2)) return 1;
    } else if (is_L(a)) {
      if (linking) { if (!libpath(a + 2)) return 1; }
      else dirs[ndirs++] = a + 2;
    } else if (CL_DRIVER && !linking && is_libpath(a)) {
      // pkg-config --msvc-syntax's spelling, for the linker only
      dirs[ndirs++] = a + 9;
    } else if (!arg(a)) {
      return 1;
    }
  }
  if (ndirs) {
    if (!linking && !arg(L"/link")) return 1;
    for (int i = 0; i < ndirs; i++) if (!libpath(dirs[i])) return 1;
  }

  STARTUPINFOW si = {.cb = sizeof si};
  PROCESS_INFORMATION pi;
  if (!CreateProcessW(NULL, cmd, NULL, NULL, TRUE, 0, NULL, NULL, &si, &pi)) return 1;
  WaitForSingleObject(pi.hProcess, INFINITE);
  DWORD code = 1;
  GetExitCodeProcess(pi.hProcess, &code);
  return (int)code;
}
