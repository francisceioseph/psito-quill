// O MCP do psito-quill-mcp (D-155), sem canos nem sockets: uma linha entra, a
// resposta sai. As ferramentas são uma lista fechada; quem as responde é o
// Quill, pela função [AskQuill].
//
// Fala as duas formas do protocolo: a de 2026-07-28, em que cada pedido traz a
// versão no `_meta`, e a de antes, com o aperto de mão do `initialize`.
#pragma once

#include <functional>
#include <optional>
#include <string>

namespace pqk {

struct QuillAnswer {
  std::string text;
  bool failed = false;
};

// [program]: o nome que o programa da IA diz ter. [arguments]: um objeto JSON
// como veio, para o Quill conferir.
using AskQuill = std::function<QuillAnswer(const std::string& program, const std::string& tool,
                                           const std::string& arguments)>;

class McpProtocol {
 public:
  explicit McpProtocol(AskQuill ask) : ask_(std::move(ask)) {}

  // nullopt: uma notificação, que não se responde.
  std::optional<std::string> answer(const std::string& line);

  // O programa se renova quando o Quill se atualiza (D-164), e quem o abriu não
  // se apresenta de novo: o que se sabe dele passa de um para o outro.
  bool greeted() const { return greeted_; }
  const std::string& program() const { return program_; }
  void resume(const std::string& program) {
    greeted_ = true;
    program_ = program;
  }

  // O recado de que a lista das ferramentas mudou, na forma antiga; na nova, a
  // lista vence em poucos minutos.
  static std::string listChanged();

  // Para uma linha que passou do limite e nem foi guardada.
  static std::string tooLong();

 private:
  AskQuill ask_;
  std::string program_;
  bool greeted_ = false;
};

}  // namespace pqk
