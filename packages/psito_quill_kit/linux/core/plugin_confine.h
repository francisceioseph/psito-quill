// As travas do processo de um plugin (D-121), ligadas antes de rodar qualquer
// código dele: nada herdado do Quill, limites do sistema e um filtro de
// chamadas (seccomp) que recusa abrir arquivo, rede e processo.
#pragma once

namespace pqk {

// true só se todas as travas ligaram. Com false, o processo tem de sair sem
// rodar nada: um plugin não roda com meia proteção.
bool confinePlugin();

}  // namespace pqk
