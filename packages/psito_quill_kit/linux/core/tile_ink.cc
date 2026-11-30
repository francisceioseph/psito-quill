#include "tile_ink.h"

#include <cstdlib>

namespace pqk {

int64_t countInk(const uint8_t* rgba, int n, uint32_t paper, int tolerance) {
  const int pr = (paper >> 16) & 255, pg = (paper >> 8) & 255, pb = paper & 255;
  int64_t ink = 0;
  for (int i = 0; i < n; ++i, rgba += 4) {
    // Só o que está dentro da página: a borda meio transparente e o fundo
    // fora dela não são texto.
    if (rgba[3] != 255) continue;
    // Basta um canal longe do papel: a tinta colorida (um título vermelho)
    // também conta.
    if (std::abs(rgba[0] - pr) > tolerance || std::abs(rgba[1] - pg) > tolerance ||
        std::abs(rgba[2] - pb) > tolerance)
      ++ink;
  }
  return ink;
}

}  // namespace pqk
