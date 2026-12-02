// `cc` on a windows build machine until jig runs there (cc.nu): CLANG with --config=CFG and the
// caller's own command line after argv[0], passed through unparsed so no quoting is redone.
// The multicall llvm.exe picks clang by the name in argv[0], so CLANG names clang.exe or clang++.exe.
#include <windows.h>

#define WIDE2(s) L##s
#define WIDE(s) WIDE2(s)

int main(void) {
  const wchar_t *rest = GetCommandLineW();
  if (*rest == L'"') {
    for (rest++; *rest && *rest != L'"'; rest++) {}
    if (*rest) rest++;
  } else {
    while (*rest && *rest != L' ' && *rest != L'\t') rest++;
  }

  // clang reads -no-canonical-prefixes from its own command line only, not from the config file
  static const wchar_t head[] = L"\"" WIDE(CLANG) L"\" -no-canonical-prefixes \"--config=" WIDE(CFG) L"\"";
  static wchar_t cmd[32768];
  if (lstrlenW(rest) >= (int)(sizeof cmd / sizeof *cmd - sizeof head / sizeof *head)) return 1;
  lstrcpyW(cmd, head);
  lstrcatW(cmd, rest);

  STARTUPINFOW si = {.cb = sizeof si};
  PROCESS_INFORMATION pi;
  if (!CreateProcessW(WIDE(CLANG), cmd, NULL, NULL, TRUE, 0, NULL, NULL, &si, &pi)) return 1;
  WaitForSingleObject(pi.hProcess, INFINITE);
  DWORD code = 1;
  GetExitCodeProcess(pi.hProcess, &code);
  return (int)code;
}
