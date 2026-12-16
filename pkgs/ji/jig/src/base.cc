#include "base.h"

#include <blake3.h>
#include <fcntl.h>
#include <sys/stat.h>
#include <sys/types.h>
#ifdef _WIN32
#include <io.h>
#include <winsock2.h>
// after winsock2.h, which defines what it uses
#include <afunix.h>
#else
#include <sys/socket.h>
#include <sys/un.h>
#include <unistd.h>
#endif

#include <algorithm>
#include <array>
#include <cctype>
#include <charconv>
#include <chrono>
#include <cstdint>
#include <cstdlib>
#include <filesystem>
#include <format>
#include <fstream>
#include <ios>
#include <iterator>
#include <memory>
#include <optional>
#include <ratio>
#include <span>
#include <string>
#include <string_view>
#include <system_error>
#include <utility>
#include <vector>

#include "keys.h"

namespace jig {

UniqueFd::~UniqueFd() { Reset(); }

auto UniqueFd::operator=(UniqueFd&& other) noexcept -> UniqueFd& {
  if (this != &other) {
    Reset(other.Release());
  }
  return *this;
}

auto UniqueFd::Release() -> int {
  const int raw_fd = fd_;
  fd_ = -1;
  return raw_fd;
}

void UniqueFd::Reset(int raw_fd) {
  if (fd_ >= 0) {
    ::close(fd_);
  }
  fd_ = raw_fd;
}

namespace {
// sockaddr_un for path, or nullopt if it does not fit
auto UnixAddress(const std::string& path) -> std::optional<sockaddr_un> {
  sockaddr_un addr{};
  addr.sun_family = AF_UNIX;
  if (path.size() >= sizeof(addr.sun_path)) {
    return std::nullopt;
  }
  std::ranges::copy(path, std::begin(addr.sun_path));
  return addr;
}
}  // namespace

#ifdef _WIN32

namespace {
// Winsock must be started once per process. Never cleaned up: exit does that
auto StartWinsock() -> bool {
  static const bool started = [] {
    WSADATA data{};
    return ::WSAStartup(MAKEWORD(2, 2), &data) == 0;
  }();
  return started;
}
constexpr size_t kMaxIo = size_t{1} << 30U;  // send/recv take an int length
}  // namespace

UniqueSocket::~UniqueSocket() {
  if (valid()) {
    ::closesocket(static_cast<SOCKET>(raw_));
  }
}

auto UniqueSocket::Connect(const std::string& path) -> UniqueSocket {
  UniqueSocket out;
  const std::optional<sockaddr_un> addr = UnixAddress(path);
  if (!addr || !StartWinsock()) {
    return out;
  }
  // a Winsock socket is not inherited by children unless asked, so no SOCK_CLOEXEC
  const SOCKET raw = ::socket(AF_UNIX, SOCK_STREAM, 0);
  if (raw == INVALID_SOCKET) {
    return out;
  }
  out.raw_ = static_cast<std::uintptr_t>(raw);
  // NOLINTNEXTLINE(cppcoreguidelines-pro-type-reinterpret-cast): the sockets API is defined this way
  if (::connect(raw, reinterpret_cast<const sockaddr*>(&*addr), sizeof(*addr)) != 0) {
    return {};
  }
  return out;
}

// Windows has no SIGPIPE, so nothing like MSG_NOSIGNAL is needed
auto UniqueSocket::Send(std::string_view data) const -> std::int64_t {
  return ::send(static_cast<SOCKET>(raw_), data.data(), static_cast<int>(std::min(data.size(), kMaxIo)), 0);
}

auto UniqueSocket::Recv(std::span<char> buf) const -> std::int64_t {
  return ::recv(static_cast<SOCKET>(raw_), buf.data(), static_cast<int>(std::min(buf.size(), kMaxIo)), 0);
}

#else

UniqueSocket::~UniqueSocket() {
  if (valid()) {
    ::close(raw_);
  }
}

auto UniqueSocket::Connect(const std::string& path) -> UniqueSocket {
  UniqueSocket out;
  const std::optional<sockaddr_un> addr = UnixAddress(path);
  if (!addr) {
    return out;
  }
  out.raw_ = ::socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0);
  // NOLINTNEXTLINE(cppcoreguidelines-pro-type-reinterpret-cast): the sockets API is defined this way
  if (!out.valid() || ::connect(out.raw_, reinterpret_cast<const sockaddr*>(&*addr), sizeof(*addr)) != 0) {
    return {};
  }
  return out;
}

// MSG_NOSIGNAL: a dying cache server must degrade to a plain compile, not SIGPIPE us
auto UniqueSocket::Send(std::string_view data) const -> std::int64_t {
  return ::send(raw_, data.data(), data.size(), MSG_NOSIGNAL);
}

auto UniqueSocket::Recv(std::span<char> buf) const -> std::int64_t { return ::recv(raw_, buf.data(), buf.size(), 0); }

#endif

auto UniqueSocket::operator=(UniqueSocket&& other) noexcept -> UniqueSocket& {
  if (this != &other) {
    const UniqueSocket old(std::move(*this));
    raw_ = std::exchange(other.raw_, kInvalid);
  }
  return *this;
}

namespace {
auto ProcessId() -> unsigned long {
#ifdef _WIN32
  return ::GetCurrentProcessId();
#else
  return static_cast<unsigned long>(::getpid());
#endif
}
}  // namespace

constexpr size_t kReadChunk = size_t{1} << 16U;

auto ReadFile(const fs::path& path) -> std::optional<std::string> {
#ifdef _WIN32
  // binary, or the C runtime translates line endings; not inherited, as O_CLOEXEC
  const UniqueFd file(::_wopen(path.c_str(), _O_RDONLY | _O_BINARY | _O_NOINHERIT));
#else
  // NOLINTNEXTLINE(cppcoreguidelines-pro-type-vararg): open(2) is variadic in POSIX, no mode needed for O_RDONLY
  const UniqueFd file(::open(path.c_str(), O_RDONLY | O_CLOEXEC));
#endif
  if (!file.valid()) {
    return std::nullopt;
  }
  // read(2) returns at most ~2 GiB per call: only 0 is EOF
  struct stat info{};
  const size_t known = ::fstat(file.get(), &info) == 0 && info.st_size > 0 ? static_cast<size_t>(info.st_size) : 0;
  std::string out;
  size_t filled = 0;
  bool failed = false;
  for (size_t want = known > 0 ? known + 1 : kReadChunk; !failed; want = filled + kReadChunk) {
    out.resize_and_overwrite(want, [&](char* data, size_t capacity) -> size_t {
      const std::span<char> buf(data, capacity);
      while (filled < capacity) {
        const ssize_t got = ::read(file.get(), buf.subspan(filled).data(), capacity - filled);
        if (got <= 0) {
          failed = got < 0;
          break;
        }
        filled += static_cast<size_t>(got);
      }
      return filled;
    });
    if (filled < want) {
      break;
    }
  }
  return failed ? std::nullopt : std::optional(std::move(out));
}

auto WriteFile(const fs::path& path, std::string_view data) -> bool {
  const fs::path tmp = path.parent_path() / std::format(".jig{}.{}", ProcessId(), path.filename().string());
  std::ofstream out(tmp, std::ios::binary | std::ios::trunc);
  out.write(data.data(), static_cast<std::streamsize>(data.size()));
  out.close();  // flushes: ENOSPC on the tail shows up here, not in write()
  std::error_code error;
  if (out.fail()) {
    fs::remove(tmp, error);
    return false;
  }
  fs::rename(tmp, path, error);
  return !error;
}

void AppendLine(const std::string& path, std::string_view line) {
#ifdef _WIN32
  // FILE_APPEND_DATA alone makes each WriteFile an atomic append, as O_APPEND; the C runtime's
  // append mode seeks and then writes, so parallel writers overwrite each other
  const HANDLE file = ::CreateFileA(path.c_str(), FILE_APPEND_DATA, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE,
                                    nullptr, OPEN_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr);
  if (file == INVALID_HANDLE_VALUE) {
    return;
  }
  DWORD written = 0;
  ::WriteFile(file, line.data(), static_cast<DWORD>(line.size()), &written, nullptr);
  ::CloseHandle(file);
#else
  // NOLINTNEXTLINE(cppcoreguidelines-pro-type-vararg): open(2) is variadic in POSIX
  const UniqueFd file(::open(path.c_str(), O_WRONLY | O_APPEND | O_CREAT | O_CLOEXEC, 0644));
  if (file.valid()) {
    [[maybe_unused]] const ssize_t written = ::write(file.get(), line.data(), line.size());
  }
#endif
}

auto Env(const char* name, std::string_view fallback) -> std::string {
  const char* value = std::getenv(name);  // NOLINT(concurrency-mt-unsafe): single-threaded
  return value != nullptr ? std::string(value) : std::string(fallback);
}

auto SelfPath() -> std::optional<fs::path> {
#ifdef _WIN32
  std::wstring buf(MAX_PATH, L'\0');
  for (;;) {
    const DWORD got = ::GetModuleFileNameW(nullptr, buf.data(), static_cast<DWORD>(buf.size()));
    if (got == 0) {
      return std::nullopt;
    }
    if (got < buf.size()) {
      buf.resize(got);
      return fs::path(buf);
    }
    buf.resize(buf.size() * 2);
  }
#else
  std::error_code error;
  fs::path self = fs::read_symlink("/proc/self/exe", error);
  return error ? std::nullopt : std::optional(std::move(self));
#endif
}

auto ProgramName(std::string_view argv0) -> std::string {
  std::string name = fs::path(argv0).filename().string();
#ifdef _WIN32
  if (name.size() > 4 && (name.ends_with(".exe") || name.ends_with(".EXE"))) {
    name.resize(name.size() - 4);
  }
#endif
  return name;
}

void SetEnv(const char* name, const std::optional<std::string>& value) {
#ifdef _WIN32
  // an empty value removes it; as POSIX, the C runtime and the process environment both see it
  ::_putenv_s(name, value.value_or("").c_str());
#else
  if (value) {
    ::setenv(name, value->c_str(), 1);  // NOLINT(concurrency-mt-unsafe): single-threaded, for the child we start next
  } else {
    ::unsetenv(name);  // NOLINT(concurrency-mt-unsafe)
  }
#endif
}

auto OnPath(const std::string& name) -> std::string {
  if (!name.contains('/')) {
#ifdef _WIN32
    constexpr char kPathSep = ';';
#else
    constexpr char kPathSep = ':';
#endif
    for (const std::string& dir : Split(Env("PATH"), kPathSep)) {
      std::error_code ignored;
      if (fs::exists(fs::path(dir) / name, ignored)) {
        return (fs::path(dir) / name).string();
      }
    }
  }
  return name;
}

auto SplitWhitespace(std::string_view text) -> std::vector<std::string> {
  std::vector<std::string> out;
  size_t pos = 0;
  while (pos < text.size()) {
    while (pos < text.size() && (text.at(pos) == ' ' || text.at(pos) == '\t' || text.at(pos) == '\n')) {
      ++pos;
    }
    const size_t start = pos;
    while (pos < text.size() && text.at(pos) != ' ' && text.at(pos) != '\t' && text.at(pos) != '\n') {
      ++pos;
    }
    if (pos > start) {
      out.emplace_back(text.substr(start, pos - start));
    }
  }
  return out;
}

namespace {

// response-file words the way clang reads them (GNU style): backslash makes the next character
// literal, quotes group, unquoted whitespace separates
[[maybe_unused]] auto TokenizeGnu(std::string_view text) -> std::vector<std::string> {
  std::vector<std::string> out;
  std::string word;
  bool in_word = false;
  char quote = 0;
  for (size_t i = 0; i < text.size(); ++i) {
    char chr = text.at(i);
    if (chr == '\\' && i + 1 < text.size()) {
      chr = text.at(++i);
    } else if (quote != 0 && chr == quote) {
      quote = 0;
      continue;
    } else if (quote == 0 && (chr == '\'' || chr == '"')) {
      quote = chr;
      in_word = true;
      continue;
    } else if (quote == 0 && std::isspace(static_cast<unsigned char>(chr)) != 0) {
      if (in_word) {
        out.push_back(std::exchange(word, {}));
      }
      in_word = false;
      continue;
    }
    word += chr;
    in_word = true;
  }
  if (in_word) {
    out.push_back(word);
  }
  return out;
}

#ifdef _WIN32
// response-file words the way clang and lld read them on Windows (CommandLineToArgvW): backslashes
// are literal except before a quote, where 2n of them give n and 2n+1 give n and a literal quote
auto TokenizeWindows(std::string_view text) -> std::vector<std::string> {
  std::vector<std::string> out;
  std::string word;
  bool in_word = false;
  bool quoted = false;
  for (size_t i = 0; i < text.size(); ++i) {
    const char chr = text.at(i);
    if (chr == '\\') {
      size_t slashes = 0;
      while (i < text.size() && text.at(i) == '\\') {
        ++slashes;
        ++i;
      }
      if (i < text.size() && text.at(i) == '"') {
        word.append(slashes / 2, '\\');
        if (slashes % 2 == 1) {
          word += '"';
        } else {
          quoted = !quoted;
        }
      } else {
        word.append(slashes, '\\');
        --i;
      }
      in_word = true;
    } else if (chr == '"') {
      quoted = !quoted;
      in_word = true;
    } else if (!quoted && std::isspace(static_cast<unsigned char>(chr)) != 0) {
      if (in_word) {
        out.push_back(std::exchange(word, {}));
      }
      in_word = false;
    } else {
      word += chr;
      in_word = true;
    }
  }
  if (in_word) {
    out.push_back(word);
  }
  return out;
}
#endif

}  // namespace

auto ExpandResponseFiles(std::span<const std::string> args) -> std::vector<std::string> {
  std::vector<std::string> out;
  for (const std::string& arg : args) {
    const std::optional<std::string> body = arg.starts_with('@') ? ReadFile(arg.substr(1)) : std::nullopt;
    if (!body) {
      out.push_back(arg);
      continue;
    }
#ifdef _WIN32
    std::vector<std::string> words = TokenizeWindows(*body);
#else
    std::vector<std::string> words = TokenizeGnu(*body);
#endif
    out.insert(out.end(), std::make_move_iterator(words.begin()), std::make_move_iterator(words.end()));
  }
  return out;
}

auto SplitPathList(std::string_view text) -> std::vector<std::string> {
#ifdef _WIN32
  std::vector<std::string> out;
  std::string entry;
  for (size_t i = 0; i < text.size(); ++i) {
    const char chr = text.at(i);
    const bool drive = chr == ':' && !entry.empty() &&
                       std::isalpha(static_cast<unsigned char>(entry.back())) != 0 &&
                       (entry.size() == 1 || entry.at(entry.size() - 2) == '=') && i + 1 < text.size() &&
                       (text.at(i + 1) == '/' || text.at(i + 1) == '\\');
    if (chr == ':' && !drive) {
      if (!entry.empty()) {
        out.push_back(std::exchange(entry, {}));
      }
      continue;
    }
    entry += chr;
  }
  if (!entry.empty()) {
    out.push_back(entry);
  }
  return out;
#else
  return Split(text, ':');
#endif
}

auto Split(std::string_view text, char sep, bool keep_empty) -> std::vector<std::string> {
  std::vector<std::string> out;
  size_t start = 0;
  while (start <= text.size()) {
    size_t end = text.find(sep, start);
    if (end == std::string_view::npos) {
      end = text.size();
    }
    if (keep_empty || end > start) {
      out.emplace_back(text.substr(start, end - start));
    }
    start = end + 1;
  }
  return out;
}

auto Join(std::span<const std::string> parts, std::string_view sep) -> std::string {
  std::string out;
  for (const std::string& part : parts) {
    if (!out.empty()) {
      out += sep;
    }
    out += part;
  }
  return out;
}

auto Trim(std::string_view text) -> std::string_view {
  while (!text.empty() && (text.front() == ' ' || text.front() == '\t')) {
    text.remove_prefix(1);
  }
  while (!text.empty() && (text.back() == ' ' || text.back() == '\t')) {
    text.remove_suffix(1);
  }
  return text;
}

auto ReplaceAll(std::string text, std::string_view from, std::string_view replacement) -> std::string {
  if (from.empty()) {
    return text;
  }
  for (size_t pos = 0; (pos = text.find(from, pos)) != std::string::npos; pos += replacement.size()) {
    text.replace(pos, from.size(), replacement);
  }
  return text;
}

auto ParseUint(std::string_view text, int base) -> std::optional<std::uint64_t> {
  text = Trim(text);
  std::uint64_t value = 0;
  // NOLINTNEXTLINE(bugprone-suspicious-stringview-data-usage): from_chars takes [first, last), not a C string
  const auto [ptr, errc] = std::from_chars(text.begin(), text.end(), value, base);
  if (errc != std::errc() || ptr != text.end()) {
    return std::nullopt;
  }
  return value;
}

auto HexEncode(std::string_view bytes) -> std::string {
  std::string out;
  out.reserve(bytes.size() * 2);
  for (const char byte : bytes) {
    std::format_to(std::back_inserter(out), "{:02x}", static_cast<unsigned char>(byte));
  }
  return out;
}

struct Hasher::State {
  blake3_hasher h;
};

Hasher::Hasher() : state_(std::make_unique<State>()) { blake3_hasher_init(&state_->h); }
Hasher::~Hasher() = default;

auto Hasher::Update(std::string_view data) -> Hasher& {
  blake3_hasher_update(&state_->h, data.data(), data.size());
  return *this;
}

auto Hasher::Field(std::string_view data) -> Hasher& {
  // length-prefixed so no byte sequence inside a field can fake a boundary
  const std::string len = std::to_string(data.size()) + ":";
  blake3_hasher_update(&state_->h, len.data(), len.size());
  return Update(data);
}

auto Hasher::Finish() const -> Digest {
  std::array<std::uint8_t, Digest::kBytes> out{};
  blake3_hasher_finalize(&state_->h, out.data(), out.size());
  std::string bytes;
  for (const std::uint8_t byte : out) {
    bytes += static_cast<char>(byte);
  }
  return Digest(HexEncode(bytes));
}

auto HashOf(std::string_view data) -> Digest { return Hasher().Update(data).Finish(); }

auto Stopwatch::ElapsedMs() const -> double {
  return std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - start_).count();
}

auto OutcomeName(Outcome outcome) -> std::string_view {
  switch (outcome) {
    case Outcome::kHit:
      return "cached";
    case Outcome::kHitFail:
      return "cached-error";
    case Outcome::kMissStored:
      return "compiled";
    case Outcome::kMissStoredFail:
      return "compiled-error";
    case Outcome::kMissFail:
      return "failed";
    case Outcome::kMissUnstored:
      return "compiled-unstored";
    case Outcome::kPlainCompile:
      return "uncacheable";
    case Outcome::kPlainLink:
      return "linked";
    case Outcome::kPlainNoSource:
      return "uncacheable-nosrc";
    case Outcome::kPlainQuery:
      return "query";
    case Outcome::kPlainNoSocket:
      return "no-daemon";
  }
  return "?";
}

void LogOutcome(std::string_view tool, Outcome outcome, std::string_view subject, const Stopwatch& clock) {
  static const std::string path = Env("JIG_LOG");
  if (path.empty()) {
    return;
  }
  AppendLine(path, std::format("{}\t{}\t{}\t{:.0f}\n", tool, OutcomeName(outcome), subject, clock.ElapsedMs()));
}

}  // namespace jig
