// `cc` on a windows build machine until jig runs there (cc.nu): TOOL, then ARGS, then the
// caller's own command line after argv[0], passed through unparsed so no quoting is redone.
// The multicall llvm.exe picks its tool by the name in argv[0], so TOOL names clang.exe,
// clang++.exe or another tool (llvm-windres.exe).
#include <windows.h>

// Narrow, as Nix rewrites a content-addressed output's own path byte for byte and would miss it
// in UTF-16
static const char head[] = "\"" TOOL "\" " ARGS;

int main(void) {
  const wchar_t *rest = GetCommandLineW();
  if (*rest == L'"') {
    for (rest++; *rest && *rest != L'"'; rest++) {}
    if (*rest) rest++;
  } else {
    while (*rest && *rest != L' ' && *rest != L'\t') rest++;
  }

  static wchar_t cmd[32768];
  int n = MultiByteToWideChar(CP_UTF8, 0, head, -1, cmd, 32768);
  if (!n || lstrlenW(rest) >= 32768 - n) return 1;
  lstrcatW(cmd, rest);

  STARTUPINFOW si = {.cb = sizeof si};
  PROCESS_INFORMATION pi;
  if (!CreateProcessW(NULL, cmd, NULL, NULL, TRUE, 0, NULL, NULL, &si, &pi)) return 1;
  WaitForSingleObject(pi.hProcess, INFINITE);
  DWORD code = 1;
  GetExitCodeProcess(pi.hProcess, &code);
  return (int)code;
}
