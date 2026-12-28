// O leitor de JSON dos plugins: anda pelo texto e entrega as partes. Não
// guarda nada, para um erro do Lua (um longjmp) no meio não perder memória.
#pragma once

#include <cstddef>
#include <cstdint>
#include <map>
#include <optional>
#include <string>

namespace pqk {

class JsonScan {
 public:
  explicit JsonScan(const std::string& s) : s_(s) {}

  void space();
  bool eat(char c);
  // O próximo caractere que não é espaço, ou 0 no fim.
  char peek();
  // Uma palavra fixa: true, false, null.
  bool word(const char* w);
  bool string(std::string& out);
  // Um número, como o JSON o escreve, em [begin, end) do texto.
  bool number(size_t& begin, size_t& end);
  bool atEnd();
  // Pula um valor inteiro, de qualquer tipo, até [depth] níveis.
  bool skip(int depth);
  // Onde o próximo valor começa, já sem os espaços.
  size_t position() {
    space();
    return i_;
  }

 private:
  bool hex4(uint32_t& out);
  bool unicode(std::string& out);

  const std::string& s_;
  size_t i_ = 0;
};

// Os campos de um objeto, cada valor como está escrito. nullopt se o JSON está
// quebrado, não é um objeto ou tem níveis demais.
std::optional<std::map<std::string, std::string>> parseRawFields(const std::string& json);

// O texto de um valor cru que é uma string; nullopt se é outra coisa.
std::optional<std::string> rawString(const std::string& raw);

}  // namespace pqk
