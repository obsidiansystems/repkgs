#include "process.h"

#ifdef _WIN32
#include <windows.h>
#else
#include <fcntl.h>
#include <sys/types.h>
#include <sys/wait.h>
#include <unistd.h>
#endif

#include <array>
#include <cerrno>
#include <cstddef>
#include <cstdlib>
#include <format>
#include <optional>
#include <span>
#include <string>
#include <vector>

#include "base.h"
#include "cache_client.h"
#include "keys.h"

namespace jig {

namespace {
constexpr int kExecFailedStatus = 127;  // what sh reports for command-not-found
constexpr int kSignalStatusBase = 128;
constexpr size_t kPipeChunk = 4096;
constexpr const char* kSlotEnv = "JIG_SLOT";

// for the children we start next, as the C runtime and the process environment both see it
void SetSlotEnv(bool set) { SetEnv(kSlotEnv, set ? std::optional<std::string>("1") : std::nullopt); }
}  // namespace

Slot::Slot(CacheClient& cache, const std::string& socket_path) {
  if (!Env(kSlotEnv).empty()) {
    return;
  }
  if (!cache.connected() && !cache.Connect(socket_path)) {
    return;
  }
  // one nix build = one $NIX_BUILD_TOP. The daemon serves the build holding fewest slots first
  build_ = Env("NIX_BUILD_TOP", "-");
  if (cache.AcquireSlot(build_)) {
    cache_ = &cache;
    SetSlotEnv(true);
  }
}

Slot::~Slot() {
  if (cache_ != nullptr) {
    cache_->ReleaseSlot(build_);
    SetSlotEnv(false);
  }
}

#ifdef _WIN32

namespace {

auto Widen(std::string_view text) -> std::wstring {
  if (text.empty()) {
    return {};
  }
  const int size = ::MultiByteToWideChar(CP_UTF8, 0, text.data(), static_cast<int>(text.size()), nullptr, 0);
  std::wstring out(static_cast<size_t>(size), L'\0');
  ::MultiByteToWideChar(CP_UTF8, 0, text.data(), static_cast<int>(text.size()), out.data(), size);
  return out;
}

auto Narrow(std::wstring_view text) -> std::string {
  if (text.empty()) {
    return {};
  }
  const int size =
      ::WideCharToMultiByte(CP_UTF8, 0, text.data(), static_cast<int>(text.size()), nullptr, 0, nullptr, nullptr);
  std::string out(static_cast<size_t>(size), '\0');
  ::WideCharToMultiByte(CP_UTF8, 0, text.data(), static_cast<int>(text.size()), out.data(), size, nullptr, nullptr);
  return out;
}

// One argument quoted by the CommandLineToArgvW rules, which the C runtime's argv follows:
// backslashes are literal unless they precede a quote, where they double. As Nix's escapeArg
auto QuoteArg(const std::wstring& arg) -> std::wstring {
  if (!arg.empty() && arg.find_first_of(L" \t\n\v\"") == std::wstring::npos) {
    return arg;
  }
  std::wstring out = L"\"";
  for (auto it = arg.begin();; ++it) {
    size_t backslashes = 0;
    while (it != arg.end() && *it == L'\\') {
      ++it;
      ++backslashes;
    }
    if (it == arg.end()) {
      // escape trailing backslashes so they do not escape the closing quote
      out.append(backslashes * 2, L'\\');
      break;
    }
    if (*it == L'"') {
      out.append((backslashes * 2) + 1, L'\\');
    } else {
      out.append(backslashes, L'\\');
    }
    out += *it;
  }
  out += L'"';
  return out;
}

}  // namespace

// CreateProcessW in place of fork and execvp: it searches PATH, adding .exe, as execvp searches
// PATH. A captured stream goes to a pipe whose write end only the child holds, so reading it to
// the end waits for the child, as on POSIX. Windows has no signals: a crash is an exit status
// (0xC0000005 and the like), reported as 255, so not deterministic
auto Run(const std::string& program, std::span<const std::string> args, StderrMode stderr_mode,
         const fs::path* stdout_file) -> RunResult {
  bool capture = stderr_mode != StderrMode::kInherit;
  SECURITY_ATTRIBUTES inherit{.nLength = sizeof(SECURITY_ATTRIBUTES), .lpSecurityDescriptor = nullptr, .bInheritHandle = TRUE};
  HANDLE read_end = nullptr;
  HANDLE write_end = nullptr;
  if (capture && ::CreatePipe(&read_end, &write_end, &inherit, 0) == 0) {
    capture = false;
  }
  if (capture) {
    ::SetHandleInformation(read_end, HANDLE_FLAG_INHERIT, 0);
  }

  std::wstring quoted_args;
  for (const std::string& arg : args) {
    quoted_args += L' ';
    quoted_args += QuoteArg(Widen(arg));
  }
  std::wstring command_line = QuoteArg(Widen(program)) + quoted_args;
  // Windows caps a command line at 32767 characters, which OpenSSL's link of 846 objects passes.
  // The response file is quoted by the command line's rules; clang's GNU driver reads one GNU-style
  // unless told (backslashed paths lost their backslashes), so it is told. lld reads it this way
  constexpr size_t kMaxCommandLine = 32767;
  const std::string stem = fs::path(program).stem().string();
  const bool clang_driver = stem.contains("clang") || stem.contains("flang");
  std::optional<fs::path> response_file;
  if (command_line.size() >= kMaxCommandLine) {
    static int count = 0;
    response_file = fs::temp_directory_path() / std::format("jig-{}-{}.rsp", ::GetCurrentProcessId(), count++);
    if (!WriteFile(*response_file, Narrow(quoted_args))) {
      return RunResult{.status = kExecFailedStatus, .stderr_text = "jig: cannot write a response file\n"};
    }
    command_line = QuoteArg(Widen(program)) + (clang_driver ? L" --rsp-quoting=windows" : L"") + L' ' +
                   QuoteArg(Widen("@" + response_file->string()));
  }
  auto drop_response_file = [&] {
    if (response_file) {
      std::error_code ignored;
      fs::remove(*response_file, ignored);
    }
  };

  HANDLE stdout_handle = INVALID_HANDLE_VALUE;
  if (stdout_file != nullptr) {
    stdout_handle = ::CreateFileW(stdout_file->wstring().c_str(), GENERIC_WRITE, FILE_SHARE_READ, &inherit,
                                  CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr);
    if (stdout_handle == INVALID_HANDLE_VALUE) {
      for (HANDLE end : {read_end, write_end}) {
        if (end != nullptr) {
          ::CloseHandle(end);
        }
      }
      drop_response_file();
      return RunResult{.status = kExecFailedStatus, .stderr_text = "jig: cannot create a stdout file\n"};
    }
  }
  const auto close_stdout = [&] {
    if (stdout_handle != INVALID_HANDLE_VALUE) {
      ::CloseHandle(stdout_handle);
      stdout_handle = INVALID_HANDLE_VALUE;
    }
  };

  STARTUPINFOW startup{};
  startup.cb = sizeof(startup);
  const bool redirect = capture || stdout_handle != INVALID_HANDLE_VALUE;
  if (redirect) {
    startup.dwFlags = STARTF_USESTDHANDLES;
    startup.hStdInput = ::GetStdHandle(STD_INPUT_HANDLE);
    startup.hStdOutput = ::GetStdHandle(STD_OUTPUT_HANDLE);
    startup.hStdError = ::GetStdHandle(STD_ERROR_HANDLE);
    if (capture) {
      (stderr_mode == StderrMode::kCaptureStdout ? startup.hStdOutput : startup.hStdError) = write_end;
    }
    if (stdout_handle != INVALID_HANDLE_VALUE) {
      startup.hStdOutput = stdout_handle;
    }
  }
  PROCESS_INFORMATION process{};
  const BOOL started = ::CreateProcessW(nullptr, command_line.data(), nullptr, nullptr, redirect ? TRUE : FALSE, 0,
                                        nullptr, nullptr, &startup, &process);
  if (write_end != nullptr) {
    ::CloseHandle(write_end);
  }
  close_stdout();
  if (started == 0) {
    if (read_end != nullptr) {
      ::CloseHandle(read_end);
    }
    drop_response_file();
    return RunResult{.status = kExecFailedStatus, .stderr_text = "jig: CreateProcess failed\n"};
  }
  ::CloseHandle(process.hThread);

  RunResult result;
  if (capture) {
    std::array<char, kPipeChunk> buf{};
    DWORD got = 0;
    while (::ReadFile(read_end, buf.data(), static_cast<DWORD>(buf.size()), &got, nullptr) != 0 && got > 0) {
      result.stderr_text.append(buf.data(), got);
    }
    ::CloseHandle(read_end);
  }
  ::WaitForSingleObject(process.hProcess, INFINITE);
  DWORD code = kExecFailedStatus;
  ::GetExitCodeProcess(process.hProcess, &code);
  ::CloseHandle(process.hProcess);
  drop_response_file();
  // an NTSTATUS crash code (0xC0000005 and the like) would be negative as an int, and so look
  // deterministic: report anything past 255 as the highest, non-deterministic status
  constexpr DWORD kMaxStatus = 255;
  result.status = static_cast<int>(code <= kMaxStatus ? code : kMaxStatus);
  return result;
}

#else

auto Run(const std::string& program, std::span<const std::string> args, StderrMode stderr_mode,
         const fs::path* stdout_file) -> RunResult {
  bool capture_stderr = stderr_mode != StderrMode::kInherit;
  const int captured_fd = stderr_mode == StderrMode::kCaptureStdout ? STDOUT_FILENO : STDERR_FILENO;
  std::array<int, 2> pipe_fds{-1, -1};
  if (capture_stderr && ::pipe(pipe_fds.data()) != 0) {
    capture_stderr = false;
  }
  UniqueFd read_end(pipe_fds.at(0));
  UniqueFd write_end(pipe_fds.at(1));
  UniqueFd stdout_fd;
  if (stdout_file != nullptr) {
    stdout_fd = UniqueFd(::open(stdout_file->c_str(), O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, 0644));
    if (!stdout_fd.valid()) {
      return RunResult{.status = kExecFailedStatus, .stderr_text = "jig: cannot create a stdout file\n"};
    }
  }

  // execvp wants char* const[]. The strings outlive the child image swap, so copies suffice
  std::vector<std::string> storage;
  storage.reserve(args.size() + 1);
  storage.push_back(program);
  storage.insert(storage.end(), args.begin(), args.end());
  std::vector<char*> argv;
  argv.reserve(storage.size() + 1);
  for (std::string& arg : storage) {
    argv.push_back(arg.data());
  }
  argv.push_back(nullptr);

  const pid_t pid = ::fork();
  if (pid < 0) {
    return RunResult{.status = kExecFailedStatus, .stderr_text = "jig: fork failed\n"};
  }
  if (pid == 0) {
    if (capture_stderr) {
      ::dup2(write_end.get(), captured_fd);
      read_end.Reset();
      write_end.Reset();
    }
    if (stdout_fd.valid()) {
      ::dup2(stdout_fd.get(), STDOUT_FILENO);
    }
    ::execvp(program.c_str(), argv.data());
    _exit(kExecFailedStatus);
  }

  RunResult result;
  if (capture_stderr) {
    write_end.Reset();
    std::array<char, kPipeChunk> buf{};
    ssize_t got = 0;
    while ((got = ::read(read_end.get(), buf.data(), buf.size())) > 0) {
      result.stderr_text.append(buf.data(), static_cast<size_t>(got));
    }
  }
  int wstatus = 0;
  while (::waitpid(pid, &wstatus, 0) < 0) {
    if (errno != EINTR) {
      return result;
    }
  }
  // shell convention: death by signal N reports as 128+N
  // NOLINTNEXTLINE(misc-include-cleaner): <sys/wait.h> is the documented header for the W* macros
  result.status = WIFEXITED(wstatus) ? WEXITSTATUS(wstatus) : kSignalStatusBase + WTERMSIG(wstatus);
  return result;
}

#endif

auto Deterministic(const RunResult& run) -> bool {
  return run.status < kSignalStatusBase && !run.stderr_text.contains("unable to execute command") &&
         !run.stderr_text.contains("PLEASE submit a bug report");
}

}  // namespace jig
