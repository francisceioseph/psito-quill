#include "core/clipboard_bytes.h"

#include <algorithm>
#include <cstdint>

namespace pqk {

const std::vector<std::string> kRichTargets = {"text/html", "text/rtf"};

namespace {

void appendUtf8(std::string& out, uint32_t cp) {
  if (cp < 0x80) {
    out += static_cast<char>(cp);
  } else if (cp < 0x800) {
    out += static_cast<char>(0xC0 | (cp >> 6));
    out += static_cast<char>(0x80 | (cp & 0x3F));
  } else if (cp < 0x10000) {
    out += static_cast<char>(0xE0 | (cp >> 12));
    out += static_cast<char>(0x80 | ((cp >> 6) & 0x3F));
    out += static_cast<char>(0x80 | (cp & 0x3F));
  } else {
    out += static_cast<char>(0xF0 | (cp >> 18));
    out += static_cast<char>(0x80 | ((cp >> 12) & 0x3F));
    out += static_cast<char>(0x80 | ((cp >> 6) & 0x3F));
    out += static_cast<char>(0x80 | (cp & 0x3F));
  }
}

std::string utf16ToUtf8(const std::string& bytes, size_t start, bool bigEndian) {
  std::string out;
  auto unit = [&](size_t i) -> uint32_t {
    const auto a = static_cast<uint8_t>(bytes[i]), b = static_cast<uint8_t>(bytes[i + 1]);
    return bigEndian ? (a << 8 | b) : (b << 8 | a);
  };
  constexpr uint32_t kReplacement = 0xFFFD;
  for (size_t i = start; i + 1 < bytes.size(); i += 2) {
    const uint32_t u = unit(i);
    if (u >= 0xD800 && u <= 0xDBFF) {  // o primeiro do par
      if (i + 3 < bytes.size()) {
        const uint32_t low = unit(i + 2);
        if (low >= 0xDC00 && low <= 0xDFFF) {
          appendUtf8(out, 0x10000 + ((u - 0xD800) << 10) + (low - 0xDC00));
          i += 2;
          continue;
        }
      }
      appendUtf8(out, kReplacement);
    } else if (u >= 0xDC00 && u <= 0xDFFF) {
      appendUtf8(out, kReplacement);
    } else {
      appendUtf8(out, u);
    }
  }
  return out;
}

}  // namespace

std::string clipboardToUtf8(const std::string& bytes) {
  std::string out;
  if (bytes.size() >= 2 && static_cast<uint8_t>(bytes[0]) == 0xFF && static_cast<uint8_t>(bytes[1]) == 0xFE) {
    out = utf16ToUtf8(bytes, 2, false);
  } else if (bytes.size() >= 2 && static_cast<uint8_t>(bytes[0]) == 0xFE && static_cast<uint8_t>(bytes[1]) == 0xFF) {
    out = utf16ToUtf8(bytes, 2, true);
  } else if (bytes.rfind("\xEF\xBB\xBF", 0) == 0) {
    out = bytes.substr(3);
  } else {
    out = bytes;
  }
  while (!out.empty() && out.back() == '\0') out.pop_back();
  return out;
}

std::string pickRichTarget(const std::vector<std::string>& offered) {
  for (const auto& rich : kRichTargets) {
    if (std::find(offered.begin(), offered.end(), rich) != offered.end()) return rich;
  }
  return "";
}

}  // namespace pqk
