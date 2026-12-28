#include "json_scan.h"

#include <cstring>

namespace pqk {

namespace {

const char kReplacement[] = "\xEF\xBF\xBD";

void appendUtf8(std::string& out, uint32_t cp) {
  if (cp < 0x80) {
    out += static_cast<char>(cp);
  } else if (cp < 0x800) {
    out += static_cast<char>(0xC0 | cp >> 6);
    out += static_cast<char>(0x80 | (cp & 0x3F));
  } else if (cp < 0x10000) {
    out += static_cast<char>(0xE0 | cp >> 12);
    out += static_cast<char>(0x80 | (cp >> 6 & 0x3F));
    out += static_cast<char>(0x80 | (cp & 0x3F));
  } else {
    out += static_cast<char>(0xF0 | cp >> 18);
    out += static_cast<char>(0x80 | (cp >> 12 & 0x3F));
    out += static_cast<char>(0x80 | (cp >> 6 & 0x3F));
    out += static_cast<char>(0x80 | (cp & 0x3F));
  }
}

}  // namespace

void JsonScan::space() {
  while (i_ < s_.size() && (s_[i_] == ' ' || s_[i_] == '\n' || s_[i_] == '\r' || s_[i_] == '\t')) ++i_;
}

bool JsonScan::eat(char c) {
  space();
  if (i_ >= s_.size() || s_[i_] != c) return false;
  ++i_;
  return true;
}

char JsonScan::peek() {
  space();
  return i_ < s_.size() ? s_[i_] : '\0';
}

bool JsonScan::word(const char* w) {
  space();
  const size_t n = strlen(w);
  if (s_.compare(i_, n, w) != 0) return false;
  i_ += n;
  return true;
}

bool JsonScan::atEnd() {
  space();
  return i_ == s_.size();
}

bool JsonScan::number(size_t& begin, size_t& end) {
  space();
  begin = i_;
  const auto digits = [this] {
    const size_t from = i_;
    while (i_ < s_.size() && s_[i_] >= '0' && s_[i_] <= '9') ++i_;
    return i_ > from;
  };
  if (i_ < s_.size() && s_[i_] == '-') ++i_;
  if (!digits()) return false;
  if (i_ < s_.size() && s_[i_] == '.') {
    ++i_;
    if (!digits()) return false;
  }
  if (i_ < s_.size() && (s_[i_] == 'e' || s_[i_] == 'E')) {
    ++i_;
    if (i_ < s_.size() && (s_[i_] == '+' || s_[i_] == '-')) ++i_;
    if (!digits()) return false;
  }
  end = i_;
  return true;
}

bool JsonScan::hex4(uint32_t& out) {
  if (i_ + 4 > s_.size()) return false;
  out = 0;
  for (int k = 0; k < 4; ++k) {
    const char c = s_[i_++];
    out <<= 4;
    if (c >= '0' && c <= '9') out |= c - '0';
    else if (c >= 'a' && c <= 'f') out |= c - 'a' + 10;
    else if (c >= 'A' && c <= 'F') out |= c - 'A' + 10;
    else return false;
  }
  return true;
}

bool JsonScan::unicode(std::string& out) {
  uint32_t cp;
  if (!hex4(cp)) return false;
  if (cp >= 0xD800 && cp < 0xDC00 && s_.compare(i_, 2, "\\u") == 0) {
    const size_t back = i_;
    uint32_t low;
    i_ += 2;
    if (!hex4(low)) return false;
    if (low >= 0xDC00 && low < 0xE000) {
      cp = 0x10000 + ((cp - 0xD800) << 10) + (low - 0xDC00);
    } else {
      i_ = back;
    }
  }
  if (cp >= 0xD800 && cp < 0xE000) out += kReplacement;
  else appendUtf8(out, cp);
  return true;
}

bool JsonScan::string(std::string& out) {
  if (!eat('"')) return false;
  while (i_ < s_.size()) {
    const char c = s_[i_++];
    if (c == '"') return true;
    if (static_cast<unsigned char>(c) < 0x20) return false;
    if (c != '\\') {
      out += c;
      continue;
    }
    if (i_ >= s_.size()) return false;
    switch (s_[i_++]) {
      case '"': out += '"'; break;
      case '\\': out += '\\'; break;
      case '/': out += '/'; break;
      case 'b': out += '\b'; break;
      case 'f': out += '\f'; break;
      case 'n': out += '\n'; break;
      case 'r': out += '\r'; break;
      case 't': out += '\t'; break;
      case 'u':
        if (!unicode(out)) return false;
        break;
      default: return false;
    }
  }
  return false;
}

bool JsonScan::skip(int depth) {
  if (depth <= 0) return false;
  size_t begin, end;
  std::string text;
  switch (peek()) {
    case '"': return string(text);
    case 't': return word("true");
    case 'f': return word("false");
    case 'n': return word("null");
    case '[':
      eat('[');
      if (eat(']')) return true;
      do {
        if (!skip(depth - 1)) return false;
      } while (eat(','));
      return eat(']');
    case '{':
      eat('{');
      if (eat('}')) return true;
      do {
        text.clear();
        if (!string(text) || !eat(':') || !skip(depth - 1)) return false;
      } while (eat(','));
      return eat('}');
    default: return number(begin, end);
  }
}

std::optional<std::map<std::string, std::string>> parseRawFields(const std::string& json) {
  constexpr int kMaxDepth = 32;
  JsonScan scan(json);
  std::map<std::string, std::string> fields;
  if (!scan.eat('{')) return std::nullopt;
  if (!scan.eat('}')) {
    do {
      std::string key;
      if (!scan.string(key) || !scan.eat(':')) return std::nullopt;
      const size_t from = scan.position();
      if (!scan.skip(kMaxDepth)) return std::nullopt;
      fields[key] = json.substr(from, scan.position() - from);
    } while (scan.eat(','));
    if (!scan.eat('}')) return std::nullopt;
  }
  if (!scan.atEnd()) return std::nullopt;
  return fields;
}

std::optional<std::string> rawString(const std::string& raw) {
  JsonScan scan(raw);
  std::string out;
  if (!scan.string(out) || !scan.atEnd()) return std::nullopt;
  return out;
}

}  // namespace pqk
