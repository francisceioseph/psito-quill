// O psito-quill-mcp (D-155): o programa que a IA abre. Fala MCP pela entrada e
// pela saída padrão e repassa os pedidos ao Quill aberto, por um socket do
// sistema de arquivos. Não abre rede, não lê o livro e não sabe onde ele está.
//
//   $XDG_RUNTIME_DIR/psito-quill/ia.sock     só existe com a integração ligada
//
// Com o Quill fechado, as ferramentas continuam na lista, e cada chamada diz o
// que fazer: a IA não precisa ser reiniciada.
#include <poll.h>
#include <sys/socket.h>
#include <sys/un.h>
#include <unistd.h>

#include <cerrno>
#include <csignal>
#include <cstdlib>
#include <cstring>
#include <optional>
#include <string>

#include "core/mcp_protocol.h"
#include "core/plugin_wire.h"

namespace {

constexpr size_t kMaxLine = 1u << 20;
constexpr int kAnswerMs = 120000;

const char kClosed[] =
    "O Quill não respondeu. Peça à pessoa que abra o Psito Quill e ligue a integração em "
    "Arquivo › Preferências › Integração com IA.";

std::string socketPath() {
  // Alguns programas abrem este com um ambiente mínimo, sem a variável.
  const char* dir = getenv("XDG_RUNTIME_DIR");
  const std::string base = dir && *dir ? dir : "/run/user/" + std::to_string(getuid());
  return base + "/psito-quill/ia.sock";
}

class Quill {
 public:
  ~Quill() { drop(); }

  pqk::QuillAnswer ask(const std::string& program, const std::string& tool,
                       const std::string& arguments) {
    // Entre dois pedidos o Quill não diz nada: algo a ler aqui é a conexão que
    // caiu. Depois de enviado, um pedido nunca se repete sozinho.
    if (fd_ >= 0 && readable(0)) drop();
    if (fd_ < 0 && !open()) return {kClosed, true};
    const std::string body = R"({"programa":)" + pqk::jsonString(program) + R"(,"ferramenta":)" +
                             pqk::jsonString(tool) + R"(,"argumentos":)" + arguments + "}";
    if (pqk::writePluginMessage(fd_, body) && readable(kAnswerMs)) {
      if (const auto reply = pqk::readPluginMessage(fd_)) {
        const auto fields = pqk::parseTextFields(*reply);
        if (fields && fields->count("texto")) {
          return {fields->at("texto"), fields->count("erro") > 0};
        }
      }
    }
    drop();
    return {kClosed, true};
  }

 private:
  bool open() {
    const std::string path = socketPath();
    sockaddr_un at{};
    at.sun_family = AF_UNIX;
    if (path.size() >= sizeof at.sun_path) return false;
    memcpy(at.sun_path, path.c_str(), path.size() + 1);
    fd_ = socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0);
    if (fd_ < 0) return false;
    ucred peer{};
    socklen_t size = sizeof peer;
    if (connect(fd_, reinterpret_cast<sockaddr*>(&at), sizeof at) != 0 ||
        getsockopt(fd_, SOL_SOCKET, SO_PEERCRED, &peer, &size) != 0 || peer.uid != getuid()) {
      drop();
      return false;
    }
    return true;
  }

  bool readable(int ms) {
    pollfd p{fd_, POLLIN, 0};
    int n;
    do {
      n = poll(&p, 1, ms);
    } while (n < 0 && errno == EINTR);
    return n > 0;
  }

  void drop() {
    if (fd_ >= 0) close(fd_);
    fd_ = -1;
  }

  int fd_ = -1;
};

bool say(std::string line) {
  line += '\n';
  for (size_t at = 0; at < line.size();) {
    const ssize_t n = write(STDOUT_FILENO, line.data() + at, line.size() - at);
    if (n < 0 && errno == EINTR) continue;
    if (n <= 0) return false;
    at += static_cast<size_t>(n);
  }
  return true;
}

}  // namespace

int main() {
  signal(SIGPIPE, SIG_IGN);
  Quill quill;
  pqk::McpProtocol protocol([&quill](const std::string& program, const std::string& tool,
                                     const std::string& arguments) {
    return quill.ask(program, tool, arguments);
  });
  std::string line;
  bool tooLong = false;
  char chunk[1 << 16];
  while (true) {
    const ssize_t n = read(STDIN_FILENO, chunk, sizeof chunk);
    if (n < 0 && errno == EINTR) continue;
    if (n <= 0) return 0;
    for (ssize_t i = 0; i < n; ++i) {
      if (chunk[i] != '\n') {
        if (tooLong) continue;
        line += chunk[i];
        if (line.size() > kMaxLine) {
          tooLong = true;
          line.clear();
          line.shrink_to_fit();
        }
        continue;
      }
      std::optional<std::string> reply;
      if (tooLong) {
        reply = pqk::McpProtocol::tooLong();
      } else if (line.find_first_not_of(" \t\r") != std::string::npos) {
        reply = protocol.answer(line);
      }
      line.clear();
      tooLong = false;
      if (reply && !say(*reply)) return 0;
    }
  }
}
