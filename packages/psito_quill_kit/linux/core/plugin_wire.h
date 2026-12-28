// As mensagens entre o Quill e o processo de um plugin (D-121): 4 bytes com o
// tamanho (o menos significativo primeiro) e o corpo em JSON, até 1 MB.
//
// Os pedidos do Quill são objetos rasos, só de textos. As respostas ao plugin
// trazem listas e objetos, e vão direto ao Lua (o lua_json).
#pragma once

#include <cstddef>
#include <map>
#include <optional>
#include <string>

namespace pqk {

constexpr size_t kMaxPluginMessage = 1u << 20;

// O texto como uma string JSON, com as aspas. Um byte que não é UTF-8 vira
// U+FFFD: o Lua guarda bytes quaisquer, e o Quill recusa um corpo inválido.
std::string jsonString(const std::string& s);
void appendJsonString(std::string& out, const char* s, size_t size);

// Os campos de texto de um objeto raso. nullopt se o JSON está quebrado ou
// traz outro tipo de valor.
std::optional<std::map<std::string, std::string>> parseTextFields(const std::string& json);

// Lê uma mensagem inteira. nullopt no fim da entrada, num erro ou se o
// tamanho passa do limite.
std::optional<std::string> readPluginMessage(int fd);

bool writePluginMessage(int fd, const std::string& body);

}  // namespace pqk
