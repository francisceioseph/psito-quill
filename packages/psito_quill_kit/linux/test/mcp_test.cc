// O psito-quill-mcp (D-155): o protocolo, e o programa de verdade com um Quill
// de mentira do outro lado do socket.
#include <fcntl.h>
#include <gtest/gtest.h>
#include <poll.h>
#include <signal.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/un.h>
#include <sys/wait.h>
#include <unistd.h>

#include <cstdlib>
#include <cstring>
#include <thread>

#include "core/json_scan.h"
#include "core/mcp_protocol.h"
#include "core/plugin_wire.h"

namespace {

struct Asked {
  std::string program, tool, arguments;
};

class Mcp : public testing::Test {
 protected:
  std::vector<Asked> asked;
  pqk::QuillAnswer next{"ok", false};
  pqk::McpProtocol mcp{[this](const std::string& p, const std::string& t, const std::string& a) {
    asked.push_back({p, t, a});
    return next;
  }};
  std::string say(const std::string& line) { return mcp.answer(line).value_or("(nada)"); }
};

bool has(const std::string& s, const std::string& part) { return s.find(part) != std::string::npos; }

const std::string kMeta =
    R"("_meta":{"io.modelcontextprotocol/protocolVersion":"2026-07-28","io.modelcontextprotocol/clientInfo":{"name":"novo","version":"1"}})";

TEST_F(Mcp, FalaAFormaAntiga) {
  const auto r = say(
      R"({"jsonrpc":"2.0","id":0,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"claude-code","title":"Claude Code"}}})");
  EXPECT_TRUE(has(r, R"("id":0)")) << r;
  EXPECT_TRUE(has(r, R"("protocolVersion":"2025-06-18")")) << r;
  EXPECT_TRUE(has(r, R"("tools":{"listChanged":true})")) << r;
  EXPECT_TRUE(has(say(R"({"id":1,"method":"initialize","params":{"protocolVersion":"1999-01-01"}})"),
                  R"("protocolVersion":"2025-11-25")"));
  EXPECT_EQ(say(R"({"jsonrpc":"2.0","method":"notifications/initialized"})"), "(nada)");
  EXPECT_EQ(say(R"({"id":"a","method":"ping"})"), R"({"jsonrpc":"2.0","id":"a","result":{}})");
  const auto list = say(R"({"id":2,"method":"tools/list"})");
  EXPECT_TRUE(has(list, R"("name":"ler_capitulo")"));
  // A única que muda algo diz que muda, e não se diz destrutiva: só marca.
  const auto suggest = list.substr(list.find(R"("name":"sugerir")"));
  EXPECT_TRUE(has(suggest, R"("readOnlyHint":false,"destructiveHint":false)"));
  const auto comment = list.substr(list.find(R"("name":"comentar")"));
  EXPECT_TRUE(has(comment, R"("readOnlyHint":false,"destructiveHint":false)"));
  const auto decisions = list.substr(list.find(R"("name":"decisoes")"));
  EXPECT_TRUE(has(decisions, R"("readOnlyHint":true)"));
  const auto notes = list.substr(list.find(R"("name":"comentarios")"));
  EXPECT_TRUE(has(notes, R"("readOnlyHint":true)"));
  const auto back = list.substr(list.find(R"("name":"retirar")"));
  EXPECT_TRUE(has(back, R"("readOnlyHint":false,"destructiveHint":false)"));
  for (const char* name : {"responder_comentario", "resolver_comentario"}) {
    const auto tool = list.substr(list.find("\"name\":\"" + std::string(name) + "\""));
    EXPECT_TRUE(has(tool, R"("readOnlyHint":false,"destructiveHint":false)")) << name;
  }
  // Propor não muda o livro, e ler não escreve nada (D-165).
  for (const char* name : {"propor_estrutura", "propor_batidas", "propor_nota", "retirar_proposta"}) {
    const auto tool = list.substr(list.find("\"name\":\"" + std::string(name) + "\""));
    EXPECT_TRUE(has(tool, R"("readOnlyHint":false,"destructiveHint":false)")) << name;
  }
  for (const char* name : {"estrutura", "batidas", "notas", "rascunhos", "diagnostico", "comparar_versoes", "propostas"}) {
    auto tool = list.substr(list.find("\"name\":\"" + std::string(name) + "\""));
    tool = tool.substr(0, tool.find("openWorldHint"));
    EXPECT_TRUE(has(tool, R"("readOnlyHint":true)")) << name;
  }
  // O que se pode pedir está no esquema: sem isso, a IA não sabe que existe.
  for (const char* part : {"lote", "substituir", "formato", "resolvidos", "sugestoes", "estado"}) {
    EXPECT_TRUE(has(list, "\"" + std::string(part) + "\":{")) << part;
  }
  EXPECT_FALSE(has(list, "resultType"));
  say(R"({"id":3,"method":"tools/call","params":{"name":"livro"}})");
  ASSERT_EQ(asked.size(), 1u);
  EXPECT_EQ(asked[0].program, "Claude Code");
  EXPECT_EQ(asked[0].arguments, "{}");
}

TEST_F(Mcp, FalaAFormaNova) {
  const auto d = say(R"({"id":"d","method":"server/discover","params":{)" + kMeta + "}}");
  EXPECT_TRUE(has(d, R"("supportedVersions":["2026-07-28"])")) << d;
  EXPECT_TRUE(has(d, R"("resultType":"complete")"));
  EXPECT_TRUE(has(say(R"({"id":1,"method":"tools/list","params":{)" + kMeta + "}}"), R"("ttlMs")"));
  const auto r = say(R"({"id":2,"method":"tools/call","params":{"name":"procurar","arguments":{"texto":"pó \"x\""},)" +
                     kMeta + "}}");
  EXPECT_TRUE(has(r, R"("resultType":"complete")")) << r;
  EXPECT_EQ(asked.at(0).program, "novo");
  EXPECT_EQ(asked.at(0).arguments, R"({"texto":"pó \"x\""})");
  const auto old = say(
      R"({"id":3,"method":"tools/list","params":{"_meta":{"io.modelcontextprotocol/protocolVersion":"1900-01-01"}}})");
  EXPECT_TRUE(has(old, "-32022")) << old;
  EXPECT_TRUE(has(old, R"("requested":"1900-01-01")"));
}

TEST_F(Mcp, ORecadoDoQuillVaiComoErroDaFerramenta) {
  next = {"abra\no \"Quill\"", true};
  const auto r = say(R"({"id":1,"method":"tools/call","params":{"name":"selecao","arguments":{}}})");
  EXPECT_TRUE(has(r, R"("text":"abra\u000ao \"Quill\"")")) << r;
  EXPECT_TRUE(has(r, R"("isError":true)"));
  EXPECT_FALSE(has(r, "\n"));
}

TEST_F(Mcp, UmaMensagemEstragadaNaoDerrubaNemChegaAoQuill) {
  const std::string deep(5000, '[');
  for (const std::string& bad :
       {std::string("{"), std::string("[]"), std::string("oi"), std::string(R"({"id":1})"),
        std::string(R"({"id":{},"method":"ping"})"), std::string(R"({"id":null,"method":"ping"})"),
        R"({"id":1,"method":"ping","params":)" + deep + "}",
        std::string(R"({"id":1,"method":"tools/call","params":{"name":"apagar"}})"),
        std::string(R"({"id":1,"method":"tools/call","params":{"name":7}})"),
        std::string(R"({"id":1,"method":"tools/call","params":{"name":"livro","arguments":[1]}})"),
        std::string(R"({"id":1,"method":"tools/call","params":[]})"),
        std::string(R"({"id":1,"method":"resources/list"})")}) {
    EXPECT_TRUE(has(say(bad), R"("error")")) << bad.substr(0, 80);
  }
  EXPECT_EQ(say(R"({"id":9,"result":{}})"), "(nada)");
  EXPECT_TRUE(asked.empty());
}

// O executável, com um ambiente e um socket só do teste.
class Program {
 public:
  explicit Program(const std::string& runtime, const std::string& exe = PQK_MCP_EXE) {
    int in[2], out[2];
    if (pipe2(in, O_CLOEXEC) || pipe2(out, O_CLOEXEC)) return;
    const std::string var = "XDG_RUNTIME_DIR=" + runtime;
    pid = fork();
    if (pid == 0) {
      dup2(in[0], 0);
      dup2(out[1], 1);
      char* argv[] = {const_cast<char*>("psito-quill-mcp"), nullptr};
      char* env[] = {const_cast<char*>(var.c_str()), nullptr};
      execve(exe.c_str(), argv, env);
      _exit(127);
    }
    close(in[0]);
    close(out[1]);
    to = in[1];
    from = out[0];
  }
  ~Program() {
    end();
    close(from);
    if (pid > 0) {
      kill(pid, SIGKILL);
      waitpid(pid, nullptr, 0);
    }
  }
  void end() {
    if (to >= 0) close(to);
    to = -1;
  }
  void send(const std::string& s) {
    for (size_t at = 0; at < s.size();) {
      const ssize_t n = write(to, s.data() + at, s.size() - at);
      ASSERT_GT(n, 0);
      at += static_cast<size_t>(n);
    }
  }
  std::string line() {
    std::string s;
    char c;
    pollfd p{from, POLLIN, 0};
    while (poll(&p, 1, 5000) > 0 && read(from, &c, 1) == 1) {
      if (c == '\n') return s;
      s += c;
    }
    return "(fim)";
  }
  int exitCode() {
    int status = 0;
    waitpid(pid, &status, 0);
    pid = -1;
    return WIFEXITED(status) ? WEXITSTATUS(status) : -1;
  }
  pid_t pid = -1;
  int to = -1, from = -1;
};

const char kCall[] = R"({"id":1,"method":"tools/call","params":{"name":"livro"}})"
                     "\n";

class McpProgram : public testing::Test {
 protected:
  void SetUp() override {
    char name[] = "/tmp/quill-mcp-XXXXXX";
    ASSERT_NE(mkdtemp(name), nullptr);
    dir = name;
    mkdir((dir + "/psito-quill").c_str(), 0700);
  }
  void TearDown() override {
    if (server >= 0) close(server);
    unlink(path().c_str());
    rmdir((dir + "/psito-quill").c_str());
    rmdir(dir.c_str());
  }
  std::string path() const { return dir + "/psito-quill/ia.sock"; }
  void listenAt() {
    unlink(path().c_str());
    sockaddr_un at{};
    at.sun_family = AF_UNIX;
    memcpy(at.sun_path, path().c_str(), path().size() + 1);
    server = socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0);
    ASSERT_EQ(bind(server, reinterpret_cast<sockaddr*>(&at), sizeof at), 0);
    ASSERT_EQ(listen(server, 4), 0);
  }
  std::string dir;
  int server = -1;
};

TEST_F(McpProgram, ComOQuillFechadoDizOQueFazerEDepoisSeLigaSozinho) {
  Program p(dir);
  p.send(kCall);
  const auto closed = p.line();
  EXPECT_TRUE(has(closed, "abra o Psito Quill")) << closed;
  EXPECT_TRUE(has(closed, R"("isError":true)"));

  listenAt();
  // Duas conexões: a primeira cai depois de responder, como ao desligar.
  std::string seen;
  std::thread quill([&] {
    for (int i = 0; i < 2; ++i) {
      const int c = accept4(server, nullptr, nullptr, SOCK_CLOEXEC);
      seen = pqk::readPluginMessage(c).value_or("");
      pqk::writePluginMessage(c, R"({"texto":"Dustland )" + std::to_string(i) + R"("})");
      close(c);
    }
  });
  for (int i = 0; i < 2; ++i) {
    p.send(kCall);
    EXPECT_TRUE(has(p.line(), "Dustland " + std::to_string(i)));
    usleep(50000);
  }
  quill.join();
  EXPECT_EQ(seen, R"({"programa":"","ferramenta":"livro","argumentos":{}})");
  p.end();
  EXPECT_EQ(p.exitCode(), 0);
}

TEST_F(McpProgram, UmaRespostaEstragadaOuUmaLinhaEnormeNaoOPrendem) {
  listenAt();
  std::thread quill([&] {
    const int c = accept4(server, nullptr, nullptr, SOCK_CLOEXEC);
    pqk::readPluginMessage(c);
    pqk::writePluginMessage(c, "[lixo");
    close(c);
  });
  Program p(dir);
  p.send(kCall);
  EXPECT_TRUE(has(p.line(), R"("isError":true)"));
  quill.join();
  p.send(std::string(3u << 20, 'x') + "\n");
  EXPECT_TRUE(has(p.line(), "too long"));
  p.send("\n{\"id\":5,\"method\":\"ping\"}\n");
  EXPECT_EQ(p.line(), R"({"jsonrpc":"2.0","id":5,"result":{}})");
}

// D-164: o Quill se atualiza com a IA aberta. O programa vira o novo, na mesma
// conversa, e diz que a lista mudou.
TEST_F(McpProgram, QuandoOQuillSeAtualizaElePassaASerONovoEAvisa) {
  const std::string exe = dir + "/psito-quill-mcp", fresh = dir + "/novo";
  const auto copy = [](const std::string& to) {
    const int a = open(PQK_MCP_EXE, O_RDONLY | O_CLOEXEC);
    const int b = open(to.c_str(), O_WRONLY | O_CREAT | O_CLOEXEC, 0700);
    char block[1 << 16];
    ssize_t n;
    while ((n = read(a, block, sizeof block)) > 0) ASSERT_EQ(write(b, block, n), n);
    close(a);
    close(b);
  };
  const auto running = [](pid_t pid) {
    struct stat s {};
    stat(("/proc/" + std::to_string(pid) + "/exe").c_str(), &s);
    return s.st_ino;
  };
  copy(exe);
  {
    Program p(dir, exe);
    p.send(R"({"id":0,"method":"initialize","params":{"clientInfo":{"name":"Claude"}}})"
           "\n");
    EXPECT_TRUE(has(p.line(), "listChanged"));
    const auto old = running(p.pid);
    // Outro arquivo na pasta não é com ele.
    copy(fresh);
    p.send("{\"id\":1,\"method\":\"ping\"}\n");
    EXPECT_TRUE(has(p.line(), R"("id":1)"));
    EXPECT_EQ(running(p.pid), old);
    // Uma mensagem pela metade espera inteira, e não se perde.
    p.send(R"({"id":2,)");
    usleep(100000);
    ASSERT_EQ(rename(fresh.c_str(), exe.c_str()), 0);
    usleep(100000);
    EXPECT_EQ(running(p.pid), old);
    p.send("\"method\":\"ping\"}\n");
    EXPECT_TRUE(has(p.line(), R"("id":2)"));
    EXPECT_EQ(p.line(), R"({"jsonrpc":"2.0","method":"notifications/tools/list_changed"})");
    EXPECT_NE(running(p.pid), old);
    // A conversa continua, e quem fala continua a ser o mesmo.
    listenAt();
    std::string seen;
    std::thread quill([&] {
      const int c = accept4(server, nullptr, nullptr, SOCK_CLOEXEC);
      seen = pqk::readPluginMessage(c).value_or("");
      pqk::writePluginMessage(c, R"({"texto":"ok"})");
      close(c);
    });
    p.send(kCall);
    EXPECT_TRUE(has(p.line(), R"("text":"ok")"));
    quill.join();
    EXPECT_TRUE(has(seen, R"("programa":"Claude")")) << seen;
  }
  unlink(exe.c_str());
}

}  // namespace
