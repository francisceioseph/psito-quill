// Os bytes que outro programa põe na área do sistema (C3, D-099): o HTML
// chega em UTF-8 ou em UTF-16 com BOM (o Firefox já mandou assim), e o Dart
// e o motor querem UTF-8. E a escolha do formato rico, pela ordem das sondas.
#include "core/clipboard_bytes.h"

#include <gtest/gtest.h>

using namespace pqk;

namespace {
std::string bytes(std::initializer_list<int> b) {
  std::string s;
  for (int c : b) s += static_cast<char>(c);
  return s;
}
}  // namespace

TEST(ClipboardBytes, Utf8PuroPassaIgual) {
  EXPECT_EQ(clipboardToUtf8("<b>ação</b>"), "<b>ação</b>");
}

TEST(ClipboardBytes, Utf8ComBomPerdeOBom) {
  EXPECT_EQ(clipboardToUtf8("\xEF\xBB\xBF<p>é</p>"), "<p>é</p>");
}

TEST(ClipboardBytes, Utf16LeComBomViraUtf8) {
  // BOM, "<", "á", ">", e um emoji (par substituto: U+1F600).
  EXPECT_EQ(clipboardToUtf8(bytes({0xFF, 0xFE, '<', 0, 0xE1, 0, '>', 0, 0x3D, 0xD8, 0x00, 0xDE})),
            "<á>\xF0\x9F\x98\x80");
}

TEST(ClipboardBytes, Utf16BeComBomViraUtf8) {
  EXPECT_EQ(clipboardToUtf8(bytes({0xFE, 0xFF, 0, '<', 0, 0xE1, 0, '>'})), "<á>");
}

TEST(ClipboardBytes, ZerosNoFimSaem) {
  EXPECT_EQ(clipboardToUtf8(std::string("<p>a</p>\0\0", 10)), "<p>a</p>");
  EXPECT_EQ(clipboardToUtf8(bytes({0xFF, 0xFE, 'a', 0, 0, 0})), "a");
}

TEST(ClipboardBytes, VazioFicaVazio) {
  EXPECT_EQ(clipboardToUtf8(""), "");
  EXPECT_EQ(clipboardToUtf8("\xEF\xBB\xBF"), "");
  EXPECT_EQ(clipboardToUtf8(bytes({0xFF, 0xFE})), "");
}

TEST(ClipboardBytes, Utf16ImparOuSubstitutoSozinhoNaoQuebra) {
  // Um byte a mais no fim é ignorado; um substituto sem par vira U+FFFD.
  EXPECT_EQ(clipboardToUtf8(bytes({0xFF, 0xFE, 'a', 0, 'b'})), "a");
  EXPECT_EQ(clipboardToUtf8(bytes({0xFF, 0xFE, 0x3D, 0xD8, 'a', 0})), "\xEF\xBF\xBD" "a");
}

TEST(ClipboardBytes, OPrimeiroRicoDaOrdem) {
  EXPECT_EQ(pickRichTarget({"UTF8_STRING", "text/rtf", "text/html"}), "text/html");
  EXPECT_EQ(pickRichTarget({"TARGETS", "text/rtf", "STRING"}), "text/rtf");
}

TEST(ClipboardBytes, NenhumRicoDaVazio) {
  EXPECT_EQ(pickRichTarget({"UTF8_STRING", "text/plain;charset=utf-8", "STRING"}), "");
  EXPECT_EQ(pickRichTarget({}), "");
}
