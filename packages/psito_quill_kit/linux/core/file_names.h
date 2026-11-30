// A regra do nome na janela de salvar (C2, D-096): trocar o filtro troca a
// extensão do nome no campo. Pura, sem GTK, para o teste nativo.
#pragma once

#include <string>
#include <vector>

namespace pqk {

// [name] com a extensão [ext] (sem o ponto). Uma extensão de [known] (sem
// diferenciar maiúsculas) é trocada; sem extensão, ou com uma desconhecida, a
// nova é acrescentada, como a regra do Dart (resolveSavePath).
std::string replaceExtension(const std::string& name, const std::string& ext,
                             const std::vector<std::string>& known);

}  // namespace pqk
