// O leitor de JSON dos plugins: anda pelo texto e entrega as partes. Não
// guarda nada, para um erro do Lua (um longjmp) no meio não perder memória.
#pragma once

#include <cstddef>
#include <cstdint>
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

 private:
  bool hex4(uint32_t& out);
  bool unicode(std::string& out);

  const std::string& s_;
  size_t i_ = 0;
};

}  // namespace pqk
