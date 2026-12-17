// cygpath for a build under busybox-w32, whose paths are Windows paths already: -u and -m give
// the forward-slash form (C:/x), -w backslashes. -s/-d (8.3 names) and -l give the path as it
// is; -S and -W the system and Windows directories; -p converts a ;-separated list. An .exe
// rather than a script, as GNU make's $(shell) runs it without a shell.
#include <stdio.h>
#include <string.h>
#include <windows.h>

static void put(const char *p, char mode) {
  // a relative path stays relative, as with Cygwin's
  for (; *p; p++) {
    char c = *p;
    if (mode == 'w' && c == '/') c = '\\';
    else if (mode != 'w' && c == '\\') c = '/';
    putchar(c);
  }
}

int main(int argc, char **argv) {
  char mode = 'u', dir = 0;
  int i = 1;
  for (; i < argc && argv[i][0] == '-' && argv[i][1]; i++) {
    for (const char *o = argv[i] + 1; *o; o++) {
      switch (*o) {
      case 'u': case 'm': case 'w': mode = *o; break;
      case 'S': case 'W': dir = *o; break;
      case 's': case 'd': case 'l': case 'p': case 'a': break;
      default: fprintf(stderr, "cygpath: -%c not supported\n", *o); return 1;
      }
    }
  }
  if (dir) {
    char buf[MAX_PATH];
    UINT n = dir == 'S' ? GetSystemDirectoryA(buf, MAX_PATH) : GetWindowsDirectoryA(buf, MAX_PATH);
    if (!n) return 1;
    put(buf, mode);
    putchar('\n');
    return 0;
  }
  if (i >= argc) { fprintf(stderr, "cygpath: no path given\n"); return 1; }
  for (; i < argc; i++) { put(argv[i], mode); putchar('\n'); }
  return 0;
}
