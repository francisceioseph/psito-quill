#include "plugin_wire.h"

#include "json_scan.h"

#include <unistd.h>

#include <cerrno>
#include <cstdint>
#include <cstdio>

namespace pqk {

namespace {

const char kReplacement[] = "\xEF\xBF\xBD";

// Quantos bytes tem o caractere UTF-8 válido em s[i], ou 0.
size_t utf8Length(const char* s, size_t size, size_t i) {
  const auto at = [&](size_t k) { return static_cast<unsigned char>(s[k]); };
  const unsigned char c = at(i);
  if (c < 0x80) return 1;
  size_t n = 0;
  uint32_t cp = 0, min = 0;
  if ((c & 0xE0) == 0xC0) {
    n = 2, cp = c & 0x1F, min = 0x80;
  } else if ((c & 0xF0) == 0xE0) {
    n = 3, cp = c & 0x0F, min = 0x800;
  } else if ((c & 0xF8) == 0xF0) {
    n = 4, cp = c & 0x07, min = 0x10000;
  } else {
    return 0;
  }
  if (i + n > size) return 0;
  for (size_t k = 1; k < n; ++k) {
    if ((at(i + k) & 0xC0) != 0x80) return 0;
    cp = cp << 6 | (at(i + k) & 0x3F);
  }
  if (cp < min || cp > 0x10FFFF || (cp >= 0xD800 && cp < 0xE000)) return 0;
  return n;
}

// false no fim da entrada ou num erro.
bool readAll(int fd, char* data, size_t size) {
  while (size > 0) {
    const ssize_t n = read(fd, data, size);
    if (n < 0 && errno == EINTR) continue;
    if (n <= 0) return false;
    data += n;
    size -= static_cast<size_t>(n);
  }
  return true;
}

bool writeAll(int fd, const char* data, size_t size) {
  while (size > 0) {
    const ssize_t n = write(fd, data, size);
    if (n < 0 && errno == EINTR) continue;
    if (n <= 0) return false;
    data += n;
    size -= static_cast<size_t>(n);
  }
  return true;
}

}  // namespace

std::string jsonString(const std::string& s) {
  std::string out;
  appendJsonString(out, s.data(), s.size());
  return out;
}

void appendJsonString(std::string& out, const char* s, size_t size) {
  out += '"';
  for (size_t i = 0; i < size;) {
    const unsigned char c = static_cast<unsigned char>(s[i]);
    if (c == '"' || c == '\\') {
      out += '\\';
      out += s[i++];
    } else if (c < 0x20) {
      char escaped[8];
      snprintf(escaped, sizeof escaped, "\\u%04x", c);
      out += escaped;
      ++i;
    } else if (const size_t n = utf8Length(s, size, i)) {
      out.append(s + i, n);
      i += n;
    } else {
      out += kReplacement;
      ++i;
    }
  }
  out += '"';
}

std::optional<std::map<std::string, std::string>> parseTextFields(const std::string& json) {
  JsonScan scan(json);
  std::map<std::string, std::string> fields;
  if (!scan.eat('{')) return std::nullopt;
  if (!scan.eat('}')) {
    do {
      std::string key, value;
      if (!scan.string(key) || !scan.eat(':') || !scan.string(value)) return std::nullopt;
      fields[key] = value;
    } while (scan.eat(','));
    if (!scan.eat('}')) return std::nullopt;
  }
  if (!scan.atEnd()) return std::nullopt;
  return fields;
}

std::optional<std::string> readPluginMessage(int fd) {
  unsigned char h[4];
  if (!readAll(fd, reinterpret_cast<char*>(h), 4)) return std::nullopt;
  const uint32_t size = h[0] | h[1] << 8 | h[2] << 16 | static_cast<uint32_t>(h[3]) << 24;
  if (size > kMaxPluginMessage) return std::nullopt;
  std::string body(size, '\0');
  if (!readAll(fd, body.data(), size)) return std::nullopt;
  return body;
}

bool writePluginMessage(int fd, const std::string& body) {
  if (body.size() > kMaxPluginMessage) return false;
  const uint32_t n = static_cast<uint32_t>(body.size());
  const char h[4] = {static_cast<char>(n), static_cast<char>(n >> 8), static_cast<char>(n >> 16),
                     static_cast<char>(n >> 24)};
  return writeAll(fd, h, 4) && writeAll(fd, body.data(), body.size());
}

}  // namespace pqk
