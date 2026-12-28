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

  // Para uma linha que passou do limite e nem foi guardada.
  static std::string tooLong();

 private:
  AskQuill ask_;
  std::string program_;
};

}  // namespace pqk
