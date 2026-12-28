// O processo de um plugin (D-121): o executável de verdade, por canos, e as
// travas do sistema num processo filho.
#include <fcntl.h>
#include <gtest/gtest.h>
#include <poll.h>
#include <signal.h>
#include <sys/mman.h>
#include <sys/socket.h>
#include <sys/wait.h>
#include <unistd.h>

#include <cerrno>
#include <chrono>
#include <fstream>
#include <thread>

#include "core/plugin_confine.h"
#include "core/plugin_wire.h"

using namespace std::chrono_literals;

namespace {

class Plugin {
 public:
  Plugin() {
    int in[2], out[2];
    if (pipe2(in, O_CLOEXEC) || pipe2(out, O_CLOEXEC)) return;
    pid = fork();
    if (pid == 0) {
      dup2(in[0], 0);
      dup2(out[1], 1);
      char* argv[] = {const_cast<char*>("psito-quill-plugin"), nullptr};
      char* env[] = {nullptr};
      execve(PQK_PLUGIN_EXE, argv, env);
      _exit(127);
    }
    close(in[0]);
    close(out[1]);
    to = in[1];
    from = out[0];
  }
  ~Plugin() {
    close(to);
    close(from);
    if (pid > 0) {
      kill(pid, SIGKILL);
      waitpid(pid, nullptr, 0);
    }
  }
  void run(const std::string& code) {
    ASSERT_TRUE(pqk::writePluginMessage(
        to, "{\"tipo\":\"rodar\",\"nome\":\"t.lua\",\"codigo\":" + pqk::jsonString(code) + "}"));
  }
  void command(const std::string& id) {
    ASSERT_TRUE(pqk::writePluginMessage(to, "{\"tipo\":\"comando\",\"id\":" + pqk::jsonString(id) + "}"));
  }
  void reply(const std::string& body) { ASSERT_TRUE(pqk::writePluginMessage(to, body)); }
  bool answers(int ms) {
    pollfd p{from, POLLIN, 0};
    return poll(&p, 1, ms) > 0;
  }
  std::string next() { return answers(5000) ? pqk::readPluginMessage(from).value_or("(fim)") : "(nada)"; }
  int exitCode() {
    int status = 0;
    waitpid(pid, &status, 0);
    pid = -1;
    return WIFEXITED(status) ? WEXITSTATUS(status) : -1;
  }

  pid_t pid = -1;
  int to = -1, from = -1;
};

// Um processo que já acabou some, ou fica à espera de quem o recolha.
bool gone(pid_t pid) {
  std::ifstream stat("/proc/" + std::to_string(pid) + "/stat");
  std::string line;
  if (!std::getline(stat, line)) return true;
  return line[line.rfind(')') + 2] == 'Z';
}

}  // namespace

TEST(PluginWire, TextsSurviveTheTrip) {
  const std::string s = "olá \"aspas\" \\ \n\t — 😀";
  auto f = pqk::parseTextFields("{ \"a\" : " + pqk::jsonString(s) + ", \"b\":\"\\u00e1\\ud83d\\ude00\\/\"}");
  ASSERT_TRUE(f);
  EXPECT_EQ((*f)["a"], s);
  EXPECT_EQ((*f)["b"], "á😀/");
}

TEST(PluginWire, InvalidBytesBecomeTheReplacementCharacter) {
  EXPECT_EQ(pqk::jsonString("a\xFF\xC3"), "\"a\uFFFD\uFFFD\"");
  EXPECT_EQ(pqk::jsonString("\xED\xA0\x80"), "\"\uFFFD\uFFFD\uFFFD\"");
}

TEST(PluginWire, BrokenJsonIsRefused) {
  for (const char* s : {"", "{", "[]", "{\"a\"}", "{\"a\":1}", "{\"a\":\"b\"", "{\"a\":\"b\"} x",
                        "{\"a\":\"\\u12\"}", "{\"a\":\"b\",}", "{\"a\":\"\\q\"}"}) {
    EXPECT_FALSE(pqk::parseTextFields(s)) << s;
  }
}

TEST(PluginProcess, RunsAndKeepsItsState) {
  Plugin p;
  p.run("n = 1; psito.log('olá', n)");
  EXPECT_EQ(p.next(), "{\"tipo\":\"log\",\"texto\":\"olá\\u00091\"}");
  EXPECT_EQ(p.next(), "{\"tipo\":\"fim\"}");
  p.run("psito.log(n + 1)");
  EXPECT_EQ(p.next(), "{\"tipo\":\"log\",\"texto\":\"2\"}");
  EXPECT_EQ(p.next(), "{\"tipo\":\"fim\"}");
}

TEST(PluginProcess, LoopsAndFinalizersFailWithAnError) {
  Plugin p;
  p.run("while true do end");
  EXPECT_NE(p.next().find("interrompido"), std::string::npos);
  p.run("setmetatable({}, {__gc = function() while true do end end})");
  EXPECT_NE(p.next().find("__gc"), std::string::npos);
  p.run("local t = {} for i = 1, 1e9 do t[i] = ('x'):rep(1024) .. i end");
  EXPECT_NE(p.next().find("memória"), std::string::npos);
  p.run("psito.log('vivo')");
  EXPECT_NE(p.next().find("vivo"), std::string::npos);
}

TEST(PluginProcess, ACommandRunsItsFunction) {
  Plugin p;
  p.run("local n = 0; psito.comando('contar', function() n = n + 1; psito.log(n) end)");
  EXPECT_EQ(p.next(), "{\"tipo\":\"fim\"}");
  for (const char* n : {"1", "2"}) {
    p.command("contar");
    EXPECT_EQ(p.next(), std::string("{\"tipo\":\"log\",\"texto\":\"") + n + "\"}");
    EXPECT_EQ(p.next(), "{\"tipo\":\"fim\"}");
  }
  p.command("outro");
  EXPECT_NE(p.next().find("não liga o comando"), std::string::npos);
}

TEST(PluginProcess, AskingWaitsForTheAnswer) {
  Plugin p;
  p.run("for _, c in ipairs(psito.livro.capitulos()) do psito.log(c.titulo, c.palavras + 1) end");
  EXPECT_EQ(p.next(), "{\"tipo\":\"pedir\",\"funcao\":\"livro.capitulos\",\"args\":{}}");
  EXPECT_FALSE(p.answers(100));
  p.reply("{\"valor\":[{\"titulo\":\"Pó\",\"palavras\":41,\"parte\":null},{\"titulo\":\"Sal\",\"palavras\":2}]}");
  EXPECT_NE(p.next().find("Pó\\u000942"), std::string::npos);
  EXPECT_NE(p.next().find("Sal\\u00093"), std::string::npos);
  EXPECT_EQ(p.next(), "{\"tipo\":\"fim\"}");
}

TEST(PluginProcess, ParagraphsComeInBlocks) {
  Plugin p;
  p.run("for x in psito.livro.paragrafos('c1') do psito.log(x.texto) end");
  EXPECT_NE(p.next().find("\"de\":1"), std::string::npos);
  p.reply("{\"valor\":{\"itens\":[{\"texto\":\"um\"}],\"proximo\":2}}");
  EXPECT_NE(p.next().find("um"), std::string::npos);
  EXPECT_NE(p.next().find("\"de\":2"), std::string::npos);
  p.reply("{\"valor\":{\"itens\":[]}}");
  EXPECT_EQ(p.next(), "{\"tipo\":\"fim\"}");
}

TEST(PluginProcess, ARefusalIsAnErrorAtThePluginLine) {
  Plugin p;
  p.run("\nlocal ok, e = pcall(psito.doc.selecao)\npsito.log(ok)\nlocal s = psito.doc.selecao()");
  p.next();
  p.reply("{\"erro\":\"falta a permissão\"}");
  EXPECT_NE(p.next().find("false"), std::string::npos);
  p.next();
  p.reply("{\"erro\":\"falta a permissão\"}");
  EXPECT_NE(p.next().find("t.lua:4: falta a permissão"), std::string::npos);
}

TEST(PluginProcess, ValuesThatDoNotTravelAreErrors) {
  Plugin p;
  for (const char* v : {"print", "{print}", "{1, nil, 3}", "{1, a = 2}", "{[2.5] = 1}", "1/0", "0/0",
                        "(function() local t = {} t.t = t return t end)()", "('x'):rep(2000000)"}) {
    p.run(std::string("psito.guardar(") + v + ")");
    EXPECT_NE(p.next().find("\"erro\""), std::string::npos) << v;
  }
  p.run("psito.guardar({a = {1, 2.5, true, 'é\"'}, b = {}})");
  const std::string m = p.next();
  EXPECT_NE(m.find("\"a\":[1,2.5,true,\"é\\\"\"]"), std::string::npos) << m;
  EXPECT_NE(m.find("\"b\":{}"), std::string::npos) << m;
}

TEST(PluginProcess, ABrokenAnswerIsAnError) {
  Plugin p;
  for (const char* a : {"", "{", "[1", "{\"valor\":[1,]}", "{\"valor\":01x}", "1", "{\"valor\":\"a}",
                        "[[[[[[[[[[[[[[[[[[[[1]]]]]]]]]]]]]]]]]]]]"}) {
    p.run("psito.ler()");
    p.next();
    p.reply(a);
    EXPECT_NE(p.next().find("não se lê"), std::string::npos) << a;
  }
}

TEST(PluginProcess, AnEndlessPatternDiesWithTheKill) {
  Plugin p;
  p.run("(\"a\"):rep(3000):find((\".-\"):rep(8) .. \"b\")");
  EXPECT_FALSE(p.answers(300));
  EXPECT_FALSE(gone(p.pid));
  kill(p.pid, SIGKILL);
  EXPECT_EQ(p.next(), "(fim)");
}

TEST(PluginProcess, LogsAreShortAndFew) {
  Plugin p;
  p.run("psito.log(('x'):rep(2 * 1024 * 1024)) for i = 1, 1000 do psito.log(i) end");
  EXPECT_LT(p.next().size(), 5000u);
  int n = 1;
  while (p.next() != "{\"tipo\":\"fim\"}" && n < 2000) ++n;
  EXPECT_EQ(n, 200);
}

TEST(PluginProcess, ABadMessageEndsIt) {
  Plugin a;
  ASSERT_TRUE(pqk::writePluginMessage(a.to, "{\"tipo\":"));
  EXPECT_EQ(a.exitCode(), 65);
  Plugin b;
  const char two_mb[4] = {0, 0, 0x20, 0};
  ASSERT_EQ(write(b.to, two_mb, 4), 4);
  EXPECT_EQ(b.next(), "(fim)");
  EXPECT_EQ(b.exitCode(), 0);
}

TEST(PluginProcess, EndsWhenTheInputCloses) {
  Plugin p;
  p.run("psito.log(1)");
  p.next();
  close(p.to);
  EXPECT_EQ(p.exitCode(), 0);
}

// O Quill cai com o plugin preso num padrão de texto.
TEST(PluginProcess, DiesWithTheParent) {
  int out[2];
  ASSERT_EQ(pipe(out), 0);
  const pid_t quill = fork();
  if (quill == 0) {
    auto* p = new Plugin();
    pqk::writePluginMessage(p->to,
                            "{\"tipo\":\"rodar\",\"nome\":\"t\",\"codigo\":\"(('a'):rep(3000)):find(('.-'):rep(8) .. 'b')\"}");
    std::this_thread::sleep_for(200ms);
    const pid_t child = gone(p->pid) ? -1 : p->pid;
    if (write(out[1], &child, sizeof child) != sizeof child) _exit(1);
    raise(SIGKILL);
  }
  pid_t child = -1;
  ASSERT_EQ(read(out[0], &child, sizeof child), static_cast<ssize_t>(sizeof child));
  close(out[0]);
  close(out[1]);
  waitpid(quill, nullptr, 0);
  ASSERT_GT(child, 0) << "o plugin nem chegou a rodar";
  for (int i = 0; i < 100 && !gone(child); ++i) std::this_thread::sleep_for(20ms);
  EXPECT_TRUE(gone(child));
}

// O Lua não tem funções para isto; aqui é o processo que tenta, como faria
// quem achasse um defeito no Lua.
TEST(PluginConfine, RefusesFilesNetworkAndProcesses) {
  int in[2];
  ASSERT_EQ(pipe(in), 0);
  const int inherited = open("/etc/hostname", O_RDONLY);
  ASSERT_GE(inherited, 0);
  const pid_t pid = fork();
  if (pid == 0) {
    dup2(in[0], 0);
    if (!pqk::confinePlugin()) _exit(100);
    // Recusado pelo filtro (EPERM), e não por outro motivo.
    int bad = 0;
    char c;
    const auto refused = [](long r) { return r == -1 && errno == EPERM; };
    if (read(inherited, &c, 1) != -1 || errno != EBADF) bad |= 1;
    if (!refused(open("/etc/hostname", O_RDONLY))) bad |= 2;
    if (!refused(socket(AF_INET, SOCK_STREAM, 0))) bad |= 4;
    if (!refused(socket(AF_UNIX, SOCK_STREAM, 0))) bad |= 8;
    const pid_t f = fork();
    if (f == 0) _exit(0);
    if (!refused(f)) bad |= 16;
    char* argv[] = {const_cast<char*>("true"), nullptr};
    if (!refused(execv("/bin/true", argv))) bad |= 32;
    const auto map = [](int prot) {
      return reinterpret_cast<long>(mmap(nullptr, 4096, prot, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0));
    };
    if (!refused(map(PROT_READ | PROT_WRITE | PROT_EXEC))) bad |= 64;
    // Os outros testes podem ter deixado este processo acima do teto de
    // endereços: aqui só importa que o filtro deixe passar.
    if (refused(map(PROT_READ | PROT_WRITE))) bad |= 128;
    // O 0 seria também a saída do /bin/true, se o execv passasse.
    _exit(bad ? bad : 42);
  }
  int status = 0;
  waitpid(pid, &status, 0);
  close(inherited);
  close(in[0]);
  close(in[1]);
  ASSERT_TRUE(WIFEXITED(status)) << status;
  EXPECT_EQ(WEXITSTATUS(status), 42);
}
