// A área de transferência do sistema, em regras puras (C3, D-099): sem GTK,
// para o teste nativo.
#pragma once

#include <string>
#include <vector>

namespace pqk {

// Os formatos ricos que o motor cola bem, na ordem das sondas (c3-html,
// c3-rtf): o HTML mantém o "Corpo de texto" e as listas, o RTF não.
extern const std::vector<std::string> kRichTargets;

// Os bytes que outro programa pôs na área, em UTF-8. O UTF-16 com BOM (o
// Firefox já mandou o text/html assim) é convertido, o BOM do UTF-8 sai, e
// os zeros do fim também (alguns programas contam o terminador). Um
// substituto sem par vira U+FFFD; um byte sobrando no UTF-16 é ignorado.
std::string clipboardToUtf8(const std::string& bytes);

// O primeiro de kRichTargets entre os [offered]; "" sem nenhum.
std::string pickRichTarget(const std::vector<std::string>& offered);

}  // namespace pqk
