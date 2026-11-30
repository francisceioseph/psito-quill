// A "tinta" de um ladrilho (C1): o que nele não é papel. Serve aos testes,
// para saber se o texto digitado chegou aos pixels sem olhar a tela.
#pragma once

#include <cstdint>

namespace pqk {

// Quantos pixels opacos de [rgba] (n pixels) ficam a mais de [tolerance] da
// cor do papel [paper] (0xRRGGBB): a "tinta" de um ladrilho, no papel claro
// ou no escuro. Os transparentes e os meio transparentes (fora das páginas,
// a borda delas) não contam.
int64_t countInk(const uint8_t* rgba, int n, uint32_t paper, int tolerance);

}  // namespace pqk
