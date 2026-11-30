// A tinta de um ladrilho (C1): quantos pixels da página não são o papel.
#include <gtest/gtest.h>

#include <vector>

#include "core/tile_ink.h"

using pqk::countInk;

namespace {

// Um ladrilho de [n] pixels RGBA todos de uma cor, opacos.
std::vector<uint8_t> filled(int n, uint32_t rgb, uint8_t alpha = 255) {
  std::vector<uint8_t> px(n * 4);
  for (int i = 0; i < n; ++i) {
    px[i * 4] = static_cast<uint8_t>(rgb >> 16);
    px[i * 4 + 1] = static_cast<uint8_t>(rgb >> 8);
    px[i * 4 + 2] = static_cast<uint8_t>(rgb);
    px[i * 4 + 3] = alpha;
  }
  return px;
}

void paint(std::vector<uint8_t>& px, int i, uint32_t rgb, uint8_t alpha = 255) {
  px[i * 4] = static_cast<uint8_t>(rgb >> 16);
  px[i * 4 + 1] = static_cast<uint8_t>(rgb >> 8);
  px[i * 4 + 2] = static_cast<uint8_t>(rgb);
  px[i * 4 + 3] = alpha;
}

constexpr int kN = 256 * 256;

}  // namespace

TEST(TileInk, LadrilhoTodoPapelNaoTemTinta) {
  auto px = filled(kN, 0xFFFFFF);
  EXPECT_EQ(countInk(px.data(), kN, 0xFFFFFF, 48), 0);
}

TEST(TileInk, DezPixelsPretosSaoDezDeTinta) {
  auto px = filled(kN, 0xFFFFFF);
  for (int i = 0; i < 10; ++i) paint(px, 1000 + i, 0x000000);
  EXPECT_EQ(countInk(px.data(), kN, 0xFFFFFF, 48), 10);
}

TEST(TileInk, PertoDoPapelNaoEhTinta) {
  // O antisserrilhado fraco e o papel levemente diferente ficam dentro da
  // tolerância.
  auto px = filled(kN, 0xFFFFFF);
  paint(px, 5, 0xF0F0F0);
  paint(px, 6, 0xC0C0C0);
  EXPECT_EQ(countInk(px.data(), kN, 0xFFFFFF, 48), 1);
}

TEST(TileInk, OsTransparentesNaoContam) {
  // Fora das páginas o motor deixa transparente: não é papel nem tinta.
  auto px = filled(kN, 0x000000, 0);
  paint(px, 7, 0x000000, 128);
  EXPECT_EQ(countInk(px.data(), kN, 0xFFFFFF, 48), 0);
}

TEST(TileInk, PapelEscuroComTintaClara) {
  // O papel escuro do Quill (D-074): a tinta é clara.
  auto px = filled(kN, 0x1E1F22);
  for (int i = 0; i < 25; ++i) paint(px, i * 3, 0xE6E6E6);
  EXPECT_EQ(countInk(px.data(), kN, 0x1E1F22, 48), 25);
  // Contado contra o papel claro, o papel escuro inteiro seria "tinta" (e a
  // tinta clara, perto do branco, não).
  EXPECT_EQ(countInk(px.data(), kN, 0xFFFFFF, 48), kN - 25);
}
