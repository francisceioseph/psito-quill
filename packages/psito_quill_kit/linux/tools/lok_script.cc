// lok_script: conversa com o motor por um roteiro, e mostra o que ele responde.
//
// Serve para descobrir como a versão instalada do LibreOffice responde a um
// comando antes de escrever o código do app (os estados, os JSON, os
// callbacks). Cada linha do roteiro (na entrada padrão) é um passo:
//
//   open <arquivo>            abre ("" ou "-" para um documento novo)
//   close                     fecha o documento ativo (destroy)
//   closedoc <id>             fecha um documento pelo número (o ativo ou um
//                             de fundo, como o app faz com uma aba)
//   activate <id>             troca o ativo (o número vem no [10002] do open:
//                             {"id":n,...}; o primeiro é 1)
//   open0 <arquivo>           abre sem mandar a área visível (como o app,
//                             que manda no quadro seguinte)
//   view <escala> <x> <y> <w> <h>  a área visível, em twips
//   uno <.uno:Cmd> [json]     despacha um comando
//   values <.uno:Cmd>         getCommandValues
//   type <texto>              digita (como o IME confirmado)
//   key <charCode> <keyCode>  uma tecla (entrada e soltura)
//   click <x> <y> [n] [botão] [mod]  clique em twips (botão 1 esquerdo, 4 direito; mod 8192 = Ctrl)
//   mouse <down|move|up> <x> <y> [n] [botão] [mod]  um só evento do mouse
//                             (arrastar; mod 4096 = Shift)
//   gsel <tipo> <x> <y>       setGraphicSelection (0 início, 1 fim), em twips
//   sel                       a seleção como texto
//   selas <mime>              a seleção no formato pedido (text/html,
//                             text/rtf...), guardada para o pastesel
//   pastesel                  cola o que o selas guardou (o paste do LOK,
//                             com o formato que o motor devolveu)
//   pastetext <texto>         cola texto simples (o pasteText do Quill)
//   pastefile <mime> <arquivo>  cola os bytes do arquivo no mime pedido (o
//                             paste do LOK; as sondas do colar de fora, C3)
//   selstat <mime>            os bytes e o tempo (ms) da seleção no mime,
//                             sem imprimir o conteúdo (o copiar de um
//                             capítulo inteiro, C3)
//   save <arquivo> <formato>  salvar como
//   wait <ms>                 espera os callbacks
//   time <passo uno>          espera a fila do kit e mede, em ms, um comando
//                             ("time .uno:Cmd"), até o kit ficar livre
//   pause <ms>                espera sem esvaziar a fila do kit (o ritmo de
//                             quem digita com o motor ocupado, D-103)
//   preload <arquivo>         carrega o dicionário por um documento oculto
//   convert <src> <dst> <fmt> [flags] [opções]  abre oculto, salva e fecha
//                             ("-": documento novo; flags 1: atualiza os índices)
//   convertuno <src> <dst> <fmt> <.uno:Cmd> [json]  o convert com um comando
//                             antes de salvar (a troca no livro, D-120)
//   as <nome>                 quem assina o próximo convertuno na Revisão
//   repaint                   redesenha todos os ladrilhos
//   invert <papel> <tinta> <fonte>  o papel escuro (D-074), em rrggbb; "off" desliga
//   author <nome>             o autor dos comentários (vale no próximo open)
//   a11y on|off               setAccessibilityState (callbacks 62 e 63)
//   color <rrggbb> [tol]      conta os pixels perto da cor nos ladrilhos
//   ink <rrggbb> [tol]        a tinta (pqk::countInk, tolerância 48) das
//                             vagas pintadas do ativo, contra o papel dado
//   dump <pasta>              grava cada vaga pintada como <col>-<row>.ppm
//   # ...                     comentário
//   cron <n> uno <.uno:Cmd> [json]  ou  cron <n> key <charCode> <keyCode>
//                             repete o passo n vezes e mede, em ms, do pedido
//                             ao callback do cursor (1): a mediana, o p95 e o
//                             pior (o custo de uma tecla ou de uma macro, M5)
//   +<passo>                  o passo sem esperar depois (sem o drain e a
//                             pausa): o seguinte chega ao motor logo atrás,
//                             como no app (a tecla e a macro da cena, C4)
//
// Uso: lok_script <pasta-de-trabalho> [filtro] < roteiro
// O filtro (números de callback separados por vírgula) esconde os outros;
// sem ele, mostra tudo menos ladrilhos e invalidações.
#define LOK_USE_UNSTABLE_API
#include <LibreOfficeKit/LibreOfficeKitEnums.h>

#include <chrono>
#include <fstream>
#include <iterator>
#include <clocale>
#include <cstdlib>
#include <cstdio>
#include <iostream>
#include <algorithm>
#include <atomic>
#include <memory>
#include <mutex>
#include <set>
#include <sstream>
#include <string>
#include <thread>
#include <vector>

#include "core/lok_engine.h"

using namespace pqk;

namespace {

class Printer : public EngineSink {
 public:
  explicit Printer(std::set<int> only) : only_(std::move(only)) {}
  void onEvent(int32_t type, const std::string& payload) override {
    if (type == kEvTextSelection) {  // "mime\n" + conteúdo, para o pastesel
      std::lock_guard<std::mutex> lock(mutex_);
      auto nl = payload.find('\n');
      lastMime_ = payload.substr(0, nl);
      lastData_ = nl == std::string::npos ? "" : payload.substr(nl + 1);
    }
    if (type == LOK_CALLBACK_INVALIDATE_VISIBLE_CURSOR) cursors_++;
    if (quiet_ && type == kEvTextSelection) return;
    if (!only_.empty() && !only_.count(type)) return;
    if (only_.empty() && (type == LOK_CALLBACK_INVALIDATE_TILES || type == kEvTile)) return;
    std::string p = payload.size() > 40000 ? payload.substr(0, 40000) + "…" : payload;
    printf("  [%d] %s\n", type, p.c_str());
    fflush(stdout);
  }
  void onTileUpdated(int) override {}

  // O selstat só quer o tamanho: o conteúdo de um capítulo não vai à tela.
  void setQuiet(bool q) { quiet_ = q; }

  // Quantos callbacks de cursor chegaram (o cron espera o próximo).
  int cursors() const { return cursors_; }

  std::pair<std::string, std::string> lastSelection() {
    std::lock_guard<std::mutex> lock(mutex_);
    return {lastMime_, lastData_};
  }

 private:
  std::mutex mutex_;
  std::string lastMime_, lastData_;
  std::set<int> only_;
  std::atomic<bool> quiet_{false};
  std::atomic<int> cursors_{0};
};

}  // namespace

int main(int argc, char** argv) {
  if (argc < 2) {
    fprintf(stderr, "uso: %s <pasta-de-trabalho> [filtro] < roteiro\n", argv[0]);
    return 2;
  }
  std::set<int> only;
  if (argc > 2) {
    std::stringstream ss(argv[2]);
    std::string n;
    while (std::getline(ss, n, ',')) only.insert(std::stoi(n));
  }
  // Como o app: o GTK chama setlocale(LC_ALL, "") (LOK_SCRIPT_LOCALE=1).
  if (getenv("LOK_SCRIPT_LOCALE")) setlocale(LC_ALL, "");
  Printer sink(only);
  LokEngine e(&sink, 64);
  std::string signer;
  e.init("/usr/lib/libreoffice/program", std::string("file://") + argv[1] + "/perfil-lo");
  e.drain();
  std::this_thread::sleep_for(std::chrono::milliseconds(200));

  std::string line;
  while (std::getline(std::cin, line)) {
    if (line.empty() || line[0] == '#') continue;
    const bool noWait = line[0] == '+';
    if (noWait) line.erase(0, 1);
    printf("> %s\n", line.c_str());
    fflush(stdout);
    std::istringstream in(line);
    std::string op;
    in >> op;
    std::string rest;
    std::getline(in >> std::ws, rest);
    if (op == "open") {
      e.open(rest == "-" ? "" : rest);
      e.setViewport(1000, {0, 0, 18000, 12000});
    } else if (op == "close") {
      e.close();
    } else if (op == "closedoc") {
      e.closeDocument(std::stoi(rest));
    } else if (op == "activate") {
      e.activate(std::stoi(rest));
    } else if (op == "open0") {
      e.open(rest == "-" ? "" : rest);
    } else if (op == "view") {
      int sc = 1000;
      long long x = 0, y = 0, w = 0, h = 0;
      std::istringstream(rest) >> sc >> x >> y >> w >> h;
      e.setViewport(sc, {x, y, w, h});
    } else if (op == "uno") {
      auto sp = rest.find(' ');
      e.uno(rest.substr(0, sp), sp == std::string::npos ? "" : rest.substr(sp + 1));
    } else if (op == "convert") {
      std::istringstream a(rest);
      std::string src, dst, fmt, opts;
      int flags = 0;
      a >> src >> dst >> fmt >> flags;
      std::getline(a >> std::ws, opts);
      e.convert(1, src == "-" ? "" : src, dst, fmt, opts, flags);
    } else if (op == "convertuno") {
      std::istringstream a(rest);
      std::string src, dst, fmt, cmd, args;
      a >> src >> dst >> fmt >> cmd;
      std::getline(a >> std::ws, args);
      e.convert(1, src, dst, fmt, "", 0, cmd, args, signer);
      signer.clear();
    } else if (op == "as") {
      signer = rest;
    } else if (op == "preload") {
      e.preloadSpelling(rest);
    } else if (op == "invert") {
      if (rest == "off") {
        e.setPaperInvert(false, 0, 0, 0);
      } else {
        unsigned p = 0, k = 0, f = 0;
        std::istringstream(rest) >> std::hex >> p >> k >> f;
        e.setPaperInvert(true, p, k, f);
      }
      e.repaintAll();
    } else if (op == "repaint") {
      e.repaintAll();
    } else if (op == "author") {
      e.setAuthor(rest);
    } else if (op == "a11y") {
      e.setAccessibility(rest == "on");
    } else if (op == "color") {
      unsigned rgb = 0;
      int tol = 40;
      std::istringstream in(rest);
      in >> std::hex >> rgb >> std::dec >> tol;
      const int r = (rgb >> 16) & 255, g = (rgb >> 8) & 255, b = rgb & 255;
      std::this_thread::sleep_for(std::chrono::milliseconds(300));
      long count = 0;
      for (int i = 0; i < e.tiles().slotCount(); ++i) {
        auto& slot = e.tiles().slot(i);
        std::lock_guard<std::mutex> lock(slot.mutex);
        const uint8_t* p = slot.pixels.get();
        if (!p) continue;
        for (int j = 0; j < kTileBytes; j += 4) {
          if (std::abs(p[j] - r) <= tol && std::abs(p[j + 1] - g) <= tol && std::abs(p[j + 2] - b) <= tol) ++count;
        }
      }
      printf("  cor %06x: %ld pixels\n", rgb, count);
      fflush(stdout);
    } else if (op == "dump") {
      // Os ladrilhos pintados, um PPM por vaga (<col>-<row>.ppm), para
      // comparar o antes e o depois de um repaint pelos pixels (M6) e ver
      // onde fica uma linha de cor (o riscado ou o sublinhado, M7). Sem
      // captura de tela: são os pixels que o motor deu.
      std::this_thread::sleep_for(std::chrono::milliseconds(300));
      e.drain();
      std::string cmd = "mkdir -p '" + rest + "'";
      if (system(cmd.c_str()) != 0) continue;
      int n = 0;
      for (int i = 0; i < e.tiles().slotCount(); ++i) {
        auto& slot = e.tiles().slot(i);
        std::lock_guard<std::mutex> lock(slot.mutex);
        if (!slot.assigned || slot.dirty || !slot.pixels) continue;
        char name[64];
        snprintf(name, sizeof name, "/%d-%d.ppm", slot.key.col, slot.key.row);
        FILE* f = fopen((rest + name).c_str(), "wb");
        if (!f) continue;
        fprintf(f, "P6\n%d %d\n255\n", kTileSize, kTileSize);
        const uint8_t* p = slot.pixels.get();
        for (int j = 0; j < kTileBytes; j += 4) fwrite(p + j, 1, 3, f);
        fclose(f);
        ++n;
      }
      printf("  %d ladrilhos em %s\n", n, rest.c_str());
      fflush(stdout);
      continue;
    } else if (op == "ink") {
      unsigned paper = 0;
      int tol = 48;
      std::istringstream in(rest);
      in >> std::hex >> paper >> std::dec >> tol;
      std::this_thread::sleep_for(std::chrono::milliseconds(300));
      e.drain();
      // Pelo mesmo caminho do pqk_debug_tiles (na thread do kit).
      long long ink = 0;
      int slots = 0;
      std::istringstream lines(e.debugTiles(paper, tol));
      for (std::string line; std::getline(lines, line);) {
        ++slots;
        ink += std::stoll(line.substr(line.rfind(',') + 1));
      }
      printf("  tinta contra %06x: %lld pixels em %d vagas\n", paper, ink, slots);
      fflush(stdout);
    } else if (op == "values") {
      e.commandValues(rest);
    } else if (op == "type") {
      e.extTextInput(LOK_EXT_TEXTINPUT, rest);
      e.extTextInput(LOK_EXT_TEXTINPUT_END, "");
    } else if (op == "key") {
      int c = 0, k = 0;
      std::istringstream(rest) >> c >> k;
      e.postKey(LOK_KEYEVENT_KEYINPUT, c, k);
      e.postKey(LOK_KEYEVENT_KEYUP, c, k);
    } else if (op == "cron") {
      std::istringstream a(rest);
      int n = 0;
      std::string kind;
      a >> n >> kind;
      std::string cmd, json;
      int c = 0, k = 0;
      if (kind == "uno") {
        a >> cmd;
        std::getline(a >> std::ws, json);
      } else {
        a >> c >> k;
      }
      std::vector<double> ms;
      for (int i = 0; i < n; ++i) {
        const int before = sink.cursors();
        const auto t0 = std::chrono::steady_clock::now();
        if (kind == "uno") {
          e.uno(cmd, json);
        } else {
          e.postKey(LOK_KEYEVENT_KEYINPUT, c, k);
          e.postKey(LOK_KEYEVENT_KEYUP, c, k);
        }
        while (sink.cursors() == before &&
               std::chrono::steady_clock::now() - t0 < std::chrono::seconds(2)) {
          std::this_thread::sleep_for(std::chrono::microseconds(200));
        }
        ms.push_back(std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t0).count());
        std::this_thread::sleep_for(std::chrono::milliseconds(40));
      }
      std::sort(ms.begin(), ms.end());
      if (!ms.empty()) {
        printf("  cron %s x%d: mediana %.2f ms, p95 %.2f ms, pior %.2f ms\n", kind.c_str(), n,
               ms[ms.size() / 2], ms[std::min(ms.size() - 1, ms.size() * 95 / 100)], ms.back());
      }
      fflush(stdout);
    } else if (op == "click") {
      int x = 0, y = 0, n = 1, b = 1, m = 0;
      std::istringstream(rest) >> x >> y >> n >> b >> m;
      e.postMouse(LOK_MOUSEEVENT_MOUSEBUTTONDOWN, x, y, n, b, m);
      e.postMouse(LOK_MOUSEEVENT_MOUSEBUTTONUP, x, y, n, b, m);
    } else if (op == "mouse") {
      std::string kind;
      int x = 0, y = 0, n = 1, b = 1, m = 0;
      std::istringstream(rest) >> kind >> x >> y >> n >> b >> m;
      const int type = kind == "down"   ? LOK_MOUSEEVENT_MOUSEBUTTONDOWN
                       : kind == "move" ? LOK_MOUSEEVENT_MOUSEMOVE
                                        : LOK_MOUSEEVENT_MOUSEBUTTONUP;
      e.postMouse(type, x, y, n, b, m);
    } else if (op == "gsel") {
      int t = 0, x = 0, y = 0;
      std::istringstream(rest) >> t >> x >> y;
      e.setGraphicSelection(t, x, y);
    } else if (op == "sel") {
      e.textSelection("text/plain;charset=utf-8");
    } else if (op == "selas") {
      e.textSelection(rest);
    } else if (op == "pastesel") {
      auto [mime, data] = sink.lastSelection();
      printf("  colando %zu bytes como %s\n", data.size(), mime.c_str());
      fflush(stdout);
      e.paste(mime, data);
    } else if (op == "pastefile") {
      std::istringstream a(rest);
      std::string mime, file;
      a >> mime >> file;
      std::ifstream f(file, std::ios::binary);
      std::string data((std::istreambuf_iterator<char>(f)), std::istreambuf_iterator<char>());
      printf("  colando %zu bytes de %s como %s\n", data.size(), file.c_str(), mime.c_str());
      fflush(stdout);
      e.paste(mime, data);
    } else if (op == "selstat") {
      sink.setQuiet(true);
      const auto t0 = std::chrono::steady_clock::now();
      e.textSelection(rest);
      e.drain();
      const double ms = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t0).count();
      sink.setQuiet(false);
      auto [mime, data] = sink.lastSelection();
      printf("  selecao %s: %zu bytes em %.0f ms\n", mime.c_str(), data.size(), ms);
      fflush(stdout);
    } else if (op == "pastetext") {
      e.paste("text/plain;charset=utf-8", rest);
    } else if (op == "save") {
      auto sp = rest.rfind(' ');
      e.saveAs(rest.substr(0, sp), rest.substr(sp + 1), "");
    } else if (op == "time") {
      e.drain();
      const auto t0 = std::chrono::steady_clock::now();
      e.uno(rest, "");
      e.drain();
      printf("  tempo: %.2f ms\n",
             std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t0).count());
      fflush(stdout);
      continue;
    } else if (op == "pause") {
      std::this_thread::sleep_for(std::chrono::milliseconds(std::stoi(rest)));
      continue;
    } else if (op == "wait") {
      e.drain();
      std::this_thread::sleep_for(std::chrono::milliseconds(std::stoi(rest)));
      continue;
    } else {
      fprintf(stderr, "passo desconhecido: %s\n", op.c_str());
      continue;
    }
    if (noWait) continue;
    e.drain();
    std::this_thread::sleep_for(std::chrono::milliseconds(80));
  }
  e.drain();
  std::this_thread::sleep_for(std::chrono::milliseconds(300));
  fflush(stdout);
  _exit(0);  // os destrutores estáticos do LO derrubam o processo (D-027)
}
