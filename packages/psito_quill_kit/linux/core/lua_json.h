// Os valores que passam entre o Lua de um plugin e o Quill (D-122), em JSON.
//
// Um erro do Lua é um longjmp, que pula os destrutores: nenhum objeto com
// memória própria vive na pilha destas funções. Os textos de trabalho são de
// quem chama, e duram mais que a chamada.
#pragma once

#include <string>

struct lua_State;

namespace pqk {

// O valor em `index` vai para o fim de `out`. Uma função, um ciclo, uma lista
// com buracos, um número infinito ou mais de `limit` bytes dão um erro do Lua.
void appendJson(lua_State* L, int index, std::string& out, size_t limit);

// Põe o valor de `json` na pilha. false (e nada na pilha) se está quebrado.
bool pushJson(lua_State* L, const std::string& json, std::string& scratch);

}  // namespace pqk
