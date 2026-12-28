// O psito-quill-plugin (D-121): o processo de um plugin. Lê um pedido por vez
// na entrada, roda na caixa de areia do Lua e responde na saída. O Quill é
// quem conta o tempo, e o mata se passar.
//
//   Quill  → {"tipo":"rodar","nome":"ola/plugin.lua","codigo":"..."}
//   Quill  → {"tipo":"comando","id":"verificar"}
//   plugin → {"tipo":"log","texto":"..."}   (zero ou mais)
//   plugin → {"tipo":"pedir","funcao":"doc.selecao","args":{...}}, e espera
//   Quill  → {"valor":...}   ou   {"erro":"..."}
//   plugin → {"tipo":"fim"}   ou   {"tipo":"fim","erro":"..."}
#include <unistd.h>

#include <string>

#include "core/lua_sandbox.h"
#include "core/plugin_confine.h"
#include "core/plugin_wire.h"

namespace {

constexpr size_t kMemory = 16u << 20;
constexpr uint64_t kInstructions = 10'000'000;
constexpr size_t kMaxText = 4096;  // de uma linha do log ou de um erro
constexpr int kMaxLogs = 200;      // por pedido; o resto é ignorado

// O PluginHost lê estes códigos (plugin_process.dart).
constexpr int kExitBadMessage = 65;
constexpr int kExitNotConfined = 78;

void send(const std::string& body) {
  if (!pqk::writePluginMessage(STDOUT_FILENO, body)) _exit(0);  // o Quill se foi
}

}  // namespace

int main() {
  if (!pqk::confinePlugin()) return kExitNotConfined;
  int logs = 0;
  const auto log = [&logs](const std::string& s) {
    if (++logs > kMaxLogs) return;
    send("{\"tipo\":\"log\",\"texto\":" + pqk::jsonString(s.substr(0, kMaxText)) + "}");
  };
  const auto ask = [](const std::string& name, const std::string& args) {
    send("{\"tipo\":\"pedir\",\"funcao\":" + pqk::jsonString(name) + ",\"args\":" + args + "}");
    auto reply = pqk::readPluginMessage(STDIN_FILENO);
    if (!reply) _exit(0);  // o Quill se foi
    return std::move(*reply);
  };
  pqk::LuaSandbox sandbox(kMemory, kInstructions, log, ask);
  while (auto body = pqk::readPluginMessage(STDIN_FILENO)) {
    auto fields = pqk::parseTextFields(*body);
    body.reset();
    if (!fields) _exit(kExitBadMessage);
    logs = 0;
    pqk::LuaResult r;
    if ((*fields)["tipo"] == "rodar") {
      r = sandbox.run((*fields)["codigo"], (*fields)["nome"]);
    } else if ((*fields)["tipo"] == "comando") {
      r = sandbox.command((*fields)["id"]);
    } else {
      _exit(kExitBadMessage);
    }
    send(r.ok ? "{\"tipo\":\"fim\"}"
              : "{\"tipo\":\"fim\",\"erro\":" + pqk::jsonString(r.error.substr(0, kMaxText)) + "}");
  }
  // Sem desmontar o Lua: o sistema recolhe tudo.
  _exit(0);
}
