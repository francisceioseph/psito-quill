#include "lok_engine.h"
#include "tile_ink.h"

#define LOK_USE_UNSTABLE_API
#include <LibreOfficeKit/LibreOfficeKit.h>
#include <LibreOfficeKit/LibreOfficeKitEnums.h>
#include <LibreOfficeKit/LibreOfficeKitInit.h>

#include <unistd.h>

#include <algorithm>
#include <mutex>
#include <chrono>
#include <condition_variable>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <cstring>

namespace pqk {

namespace {

std::string toFileUrl(const std::string& path) {
  if (path.rfind("file://", 0) == 0 || path.rfind("private:", 0) == 0) return path;
  std::string out = "file://";
  static const char* hex = "0123456789ABCDEF";
  for (unsigned char c : path) {
    if (isalnum(c) || strchr("/-_.~", c)) {
      out += static_cast<char>(c);
    } else {
      out += '%';
      out += hex[c >> 4];
      out += hex[c & 15];
    }
  }
  return out;
}

std::string takeLokString(_LibreOfficeKit* kit, char* s) {
  if (!s) return {};
  std::string out(s);
  if (kit && kit->pClass->freeError) kit->pClass->freeError(s);
  else free(s);
  return out;
}

// Payload do LOK_CALLBACK_INVALIDATE_TILES: "x, y, w, h[, parte[, modo]]" ou
// "EMPTY[, parte[, modo]]". Devolve false para "tudo".
bool parseRect(const std::string& payload, TwipRect* r) {
  if (payload.rfind("EMPTY", 0) == 0) return false;
  long long x, y, w, h;
  if (sscanf(payload.c_str(), "%lld, %lld, %lld, %lld", &x, &y, &w, &h) != 4)
    return false;
  *r = {x, y, w, h};
  return true;
}

}  // namespace

int64_t residentBytes() {
  long pages = 0, resident = 0;
  FILE* f = fopen("/proc/self/statm", "r");
  if (!f) return -1;
  if (fscanf(f, "%ld %ld", &pages, &resident) != 2) resident = -1;
  fclose(f);
  return resident < 0 ? -1 : static_cast<int64_t>(resident) * sysconf(_SC_PAGESIZE);
}

LokEngine::LokEngine(EngineSink* sink, int tileSlots)
    : sink_(sink),
      cache_(tileSlots),
      queue_("pqk-kit"),
      announced_(tileSlots, false),
      announcedKey_(tileSlots),
      scratch_(std::make_unique<uint8_t[]>(kTileBytes)) {}

LokEngine::~LokEngine() { shutdown(); }

// As línguas da ortografia: as do Quill e as vizinhas. O dicionário de cada
// uma vem do sistema (hunspell-pt-br, hunspell-en-us...).
const char* const kSpellLanguages = "pt_BR pt_PT en_US en_GB es_ES fr_FR de_DE it_IT";

void LokEngine::prepareEnvironment() {
  // Sem esta lista, o LOK desliga a ortografia ("No language allowlisted").
  // Quem rodar com a variável já definida escolhe as línguas.
  setenv("LOK_ALLOWLIST_LANGUAGES", kSpellLanguages, 0);
  // Os avisos do LibreOffice não vão para o terminal (privacidade, D-041).
  // Quem depura define o SAL_LOG antes, e ele vale.
  setenv("SAL_LOG", "-WARN-INFO", 0);
}

void LokEngine::init(const std::string& installPath, const std::string& profileUrl) {
  queue_.post([this, installPath, profileUrl] {
    if (kit_) return;
    // No app, o main já chamou (D-072): aqui, com as variáveis definidas, o
    // setenv não escreve nada. Vale para as ferramentas (lok_script, testes).
    prepareEnvironment();
    kit_ = lok_init_2(installPath.c_str(),
                      profileUrl.empty() ? nullptr : profileUrl.c_str());
    if (!kit_) {
      sink_->onEvent(kEvInitFailed, "lok_init_2 falhou em " + installPath);
      return;
    }
    // O app desenha comentários, cursor e seleção; o motor só o papel.
    kit_->pClass->setOptionalFeatures(
        kit_, LOK_FEATURE_DOCUMENT_PASSWORD | LOK_FEATURE_NO_TILED_ANNOTATIONS |
                  LOK_FEATURE_RANGE_HEADERS | LOK_FEATURE_VIEWID_IN_VISCURSOR_INVALIDATION_CALLBACK);
    kit_->pClass->registerCallback(kit_, &LokEngine::officeCallback, this);
    std::string version = takeLokString(kit_, kit_->pClass->getVersionInfo(kit_));
    sink_->onEvent(kEvReady, version);
  });
}

void LokEngine::open(const std::string& path) {
  queue_.post([this, path] {
    if (!kit_) {
      sink_->onEvent(kEvOpenFailed, "motor não iniciado");
      return;
    }
    if (spellDoc_) {
      spellDoc_->pClass->destroy(spellDoc_);
      spellDoc_ = nullptr;
    }
    const std::string url = path.empty() ? "private:factory/swriter" : toFileUrl(path);
    auto* doc = kit_->pClass->documentLoadWithOptions(kit_, url.c_str(), "Language=pt-BR");
    if (!doc) {
      sink_->onEvent(kEvOpenFailed,
                     takeLokString(kit_, kit_->pClass->getError(kit_)));
      return;
    }
    auto d = std::make_unique<Doc>();
    d->engine = this;
    d->id = nextId_++;
    d->doc = doc;
    d->tileMode = LOK_TILEMODE_RGBA;
    d->view = doc->pClass->getView(doc);
    // O novo vira o ativo. O callback entra antes de tudo (o getDocumentSize
    // monta as páginas e manda a contagem de palavras nessa hora; sem o
    // callback, ela se perde), mas o que chegar antes do OPENED fica guardado
    // e sai logo depois dele: o Dart descarta os eventos de documento até o
    // OPENED (D-054).
    makeActive(d.get());
    doc->pClass->initializeForRendering(doc, renderOptions(author_).c_str());
    doc->pClass->registerCallback(doc, &LokEngine::lokCallback, d.get());
    d->tileMode = doc->pClass->getTileMode ? doc->pClass->getTileMode(doc) : LOK_TILEMODE_RGBA;
    tileMode_ = d->tileMode;
    sink_->onEvent(kEvOpened, sizeJson(*d));
    std::vector<std::pair<int, std::string>> early;
    {
      std::lock_guard<std::mutex> lock(d->mutex);
      d->announced = true;
      early.swap(d->early);
    }
    for (auto& [type, payload] : early) handleCallback(type, payload);
    docs_.push_back(std::move(d));
    scheduleRender();
  });
}

void LokEngine::makeActive(Doc* d) {
  activeId_ = d ? d->id : 0;
  doc_ = d ? d->doc : nullptr;
  tileMode_ = d ? d->tileMode : 0;
  view_ = d ? d->view : -1;
  focusView();
  cache_.clear();
  std::fill(announced_.begin(), announced_.end(), false);
  // A área visível é a do Dart, que manda a do documento novo logo depois.
  viewport_ = {};
}

void LokEngine::focusView() {
  if (doc_ && view_ >= 0) doc_->pClass->setView(doc_, view_);
}

std::string LokEngine::sizeJson(const Doc& d) {
  long w = 0, h = 0;
  d.doc->pClass->getDocumentSize(d.doc, &w, &h);
  char buf[192];
  snprintf(buf, sizeof buf, "{\"id\":%d,\"width\":%ld,\"height\":%ld,\"parts\":%d}", d.id, w, h,
           d.doc->pClass->getParts(d.doc));
  return buf;
}

void LokEngine::activate(int id) {
  queue_.post([this, id] {
    for (auto& d : docs_) {
      if (d->id != id) continue;
      makeActive(d.get());
      sink_->onEvent(kEvActivated, sizeJson(*d));
      return;
    }
  });
}

void LokEngine::destroyDoc(int id) {
  for (auto it = docs_.begin(); it != docs_.end(); ++it) {
    if ((*it)->id != id) continue;
    if (activeId_ == id) makeActive(nullptr);
    (*it)->doc->pClass->destroy((*it)->doc);
    docs_.erase(it);
    sink_->onEvent(kEvClosed, std::to_string(id));
    return;
  }
}

void LokEngine::close() {
  queue_.post([this] {
    if (activeId_ == 0) {
      sink_->onEvent(kEvClosed, "0");
      return;
    }
    destroyDoc(activeId_);
  });
}

void LokEngine::closeDocument(int id) {
  queue_.post([this, id] { destroyDoc(id); });
}

void LokEngine::setViewport(int32_t scaleMilli, const TwipRect& visible) {
  queue_.post([this, scaleMilli, visible] {
    scaleMilli_ = scaleMilli;
    viewport_ = visible;
    if (doc_ && doc_->pClass->setClientVisibleArea)
      doc_->pClass->setClientVisibleArea(doc_, visible.x, visible.y, visible.w,
                                         visible.h);
    scheduleRender();
  });
}

void LokEngine::postKey(int type, int charCode, int keyCode) {
  if (type == LOK_KEYEVENT_KEYINPUT) {
    std::lock_guard<std::mutex> lock(latencyMutex_);
    if (!keyPending_) {  // mede a partir da primeira tecla ainda sem ladrilho
      keyPending_ = true;
      keyInvalidated_ = false;
      keyTime_ = Clock::now();
    }
  }
  queue_.post([this, type, charCode, keyCode] {
    if (doc_) doc_->pClass->postKeyEvent(doc_, type, charCode, keyCode);
  });
}

void LokEngine::postMouse(int type, int x, int y, int count, int buttons, int modifier) {
  queue_.post([=, this] {
    if (doc_) doc_->pClass->postMouseEvent(doc_, type, x, y, count, buttons, modifier);
  });
}

void LokEngine::setGraphicSelection(int type, int x, int y) {
  queue_.post([=, this] {
    if (doc_) doc_->pClass->setGraphicSelection(doc_, type, x, y);
  });
}

void LokEngine::uno(const std::string& command, const std::string& argsJson) {
  queue_.post([this, command, argsJson] {
    if (!doc_) return;
    focusView();
    doc_->pClass->postUnoCommand(doc_, command.c_str(), argsJson.empty() ? nullptr : argsJson.c_str(), true);
  });
}

void LokEngine::saveAs(const std::string& path, const std::string& format,
                       const std::string& options) {
  queue_.post([this, path, format, options] {
    if (!doc_) {
      sink_->onEvent(kEvSaveFailed, "nenhum documento aberto");
      return;
    }
    const std::string url = toFileUrl(path);
    int ok = doc_->pClass->saveAs(doc_, url.c_str(),
                                  format.empty() ? nullptr : format.c_str(),
                                  options.empty() ? nullptr : options.c_str());
    if (ok)
      sink_->onEvent(kEvSaved, path);
    else
      sink_->onEvent(kEvSaveFailed, takeLokString(kit_, kit_->pClass->getError(kit_)));
  });
}

void LokEngine::commandValues(const std::string& command) {
  queue_.post([this, command] {
    if (!doc_) return;
    focusView();
    char* v = doc_->pClass->getCommandValues(doc_, command.c_str());
    std::string json = v ? v : "";
    free(v);
    sink_->onEvent(kEvCommandValues, command + "\n" + json);
  });
}

void LokEngine::extTextInput(int type, const std::string& text) {
  if (type == LOK_EXT_TEXTINPUT_END) {  // mede como uma tecla
    std::lock_guard<std::mutex> lock(latencyMutex_);
    if (!keyPending_) {
      keyPending_ = true;
      keyInvalidated_ = false;
      keyTime_ = Clock::now();
    }
  }
  queue_.post([this, type, text] {
    if (doc_ && doc_->pClass->postWindowExtTextInputEvent)
      doc_->pClass->postWindowExtTextInputEvent(doc_, 0, type, text.c_str());
  });
}

void LokEngine::textSelection(const std::string& mime) {
  queue_.post([this, mime] {
    if (!doc_) return;
    char* used = nullptr;
    char* text = doc_->pClass->getTextSelection(doc_, mime.c_str(), &used);
    std::string usedMime = used ? used : mime;
    std::string out = text ? text : "";
    free(used);
    free(text);
    sink_->onEvent(kEvTextSelection, usedMime + "\n" + out);
  });
}

void LokEngine::copySelection(std::function<void(std::string html, std::string text)> done) {
  queue_.post([this, done = std::move(done)] {
    if (!doc_) {
      done("", "");
      return;
    }
    auto read = [this](const char* mime) {
      char* used = nullptr;
      char* text = doc_->pClass->getTextSelection(doc_, mime, &used);
      std::string out = text ? text : "";
      free(used);
      free(text);
      return out;
    };
    std::string html = read("text/html");
    std::string text = read("text/plain;charset=utf-8");
    done(std::move(html), std::move(text));
  });
}

void LokEngine::enqueue(std::function<void()> task) { queue_.post(std::move(task)); }

void LokEngine::paste(const std::string& mime, const std::string& data) {
  queue_.post([this, mime, data] {
    if (doc_) doc_->pClass->paste(doc_, mime.c_str(), data.data(), data.size());
  });
}

void LokEngine::trimMemory(int target) {
  queue_.post([this, target] {
    if (kit_ && kit_->pClass->trimMemory) kit_->pClass->trimMemory(kit_, target);
  });
}

void LokEngine::setAccessibility(bool on) {
  queue_.post([this, on] {
    if (!doc_ || !doc_->pClass->setAccessibilityState) return;
    doc_->pClass->setAccessibilityState(doc_, doc_->pClass->getView(doc_), on);
  });
}

void LokEngine::setAuthor(const std::string& name) {
  queue_.post([this, name] { author_ = name; });
}

std::string LokEngine::renderOptions(const std::string& author) {
  if (author.empty()) return "{}";
  std::string v;
  for (unsigned char c : author) {
    if (c == '"' || c == '\\') {
      v += '\\';
      v += static_cast<char>(c);
    } else if (c < 0x20) {
      v += ' ';
    } else {
      v += static_cast<char>(c);
    }
  }
  return "{\".uno:Author\":{\"type\":\"string\",\"value\":\"" + v + "\"}}";
}

void LokEngine::preloadSpelling(const std::string& path) {
  queue_.post([this, path] {
    if (!kit_ || spellDoc_ || !docs_.empty()) {
      std::remove(path.c_str());
      return;
    }
    spellDoc_ = kit_->pClass->documentLoadWithOptions(kit_, toFileUrl(path).c_str(), "Language=pt-BR");
    std::remove(path.c_str());
  });
}

void LokEngine::convert(int id, const std::string& src, const std::string& dst,
                        const std::string& format, const std::string& options, int flags,
                        const std::string& command, const std::string& args,
                        const std::string& author) {
  queue_.post([this, id, src, dst, format, options, flags, command, args, author] {
    auto reply = [&](bool ok, const std::string& error) {
      std::string e;
      for (char c : error) {
        if (c == '"' || c == '\\') e += '\\';
        if (static_cast<unsigned char>(c) >= 0x20) e += c;
      }
      sink_->onEvent(kEvConverted, "{\"id\":" + std::to_string(id) + ",\"ok\":" +
                                       (ok ? "true" : "false") + ",\"error\":\"" + e + "\"}");
    };
    if (!kit_) return reply(false, "motor não iniciado");
    const std::string url = src.empty() ? "private:factory/swriter" : toFileUrl(src);
    auto* doc = kit_->pClass->documentLoadWithOptions(kit_, url.c_str(), "Language=pt-BR");
    if (!doc) return reply(false, takeLokString(kit_, kit_->pClass->getError(kit_)));
    // O sumário e os índices (o compilar, D-086), ou o comando pedido (a troca
    // no livro, D-120).
    const std::string cmd = flags & 1 ? ".uno:UpdateAllIndexes" : command;
    if (!cmd.empty()) {
      // O LOK despacha o comando na thread dele: a resposta
      // (UNO_COMMAND_RESULT) chega pelo callback do documento oculto, e só
      // então se salva.
      struct Wait {
        std::mutex m;
        std::condition_variable cv;
        bool done = false;
        bool macro = false;
        bool ok = false;
        std::string name;
      } wait;
      // O motor devolve o nome escapado em JSON (`macro:\/\/\/`): de uma macro,
      // o prefixo basta, porque este documento só roda uma.
      wait.macro = cmd.rfind("macro:", 0) == 0;
      wait.name = wait.macro ? "macro:" : cmd;
      doc->pClass->registerCallback(
          doc,
          [](int type, const char* payload, void* data) {
            auto* w = static_cast<Wait*>(data);
            if (type != LOK_CALLBACK_UNO_COMMAND_RESULT || !payload ||
                !std::strstr(payload, w->name.c_str()))
              return;
            std::lock_guard<std::mutex> lock(w->m);
            const char* success = std::strstr(payload, "\"success\":");
            w->ok = success && std::strncmp(success + 10 + std::strspn(success + 10, " "), "true", 4) == 0;
            w->done = true;
            w->cv.notify_all();
          },
          &wait);
      int views[4] = {-1, -1, -1, -1};
      if (doc->pClass->getViewIds(doc, views, 4) && views[0] >= 0) doc->pClass->setView(doc, views[0]);
      if (!author.empty()) doc->pClass->initializeForRendering(doc, renderOptions(author).c_str());
      doc->pClass->postUnoCommand(doc, cmd.c_str(), args.empty() ? nullptr : args.c_str(), true);
      bool answered = false;
      {
        std::unique_lock<std::mutex> lock(wait.m);
        answered = wait.cv.wait_for(lock, std::chrono::seconds(120), [&] { return wait.done; });
      }
      doc->pClass->registerCallback(doc, nullptr, nullptr);
      if (!answered && !command.empty()) {
        doc->pClass->destroy(doc);
        focusView();
        return reply(false, "o comando não respondeu");
      }
      // De um `.uno:`, o success não é confiável (D-029); de uma macro, é: a
      // que não rodou deixaria o arquivo sem a mudança.
      if (wait.macro && !wait.ok) {
        doc->pClass->destroy(doc);
        focusView();
        return reply(false, "a macro não rodou");
      }
    }
    int ok = doc->pClass->saveAs(doc, toFileUrl(dst).c_str(), format.c_str(),
                                 options.empty() ? nullptr : options.c_str());
    std::string error = ok ? "" : takeLokString(kit_, kit_->pClass->getError(kit_));
    doc->pClass->destroy(doc);
    focusView();
    reply(ok, error);
  });
}

void LokEngine::repaintAll() {
  queue_.post([this] {
    cache_.invalidateAll();
    scheduleRender();
  });
}

void LokEngine::buildInvertLut(uint8_t lut[3][256], uint32_t paper, uint32_t ink, uint32_t srcPaper) {
  // A luminosidade do papel claro do motor vai ao papel escuro; o preto, à
  // tinta. No meio, uma reta (o cinza-escuro de um DOCX vira um cinza-claro).
  const int sr = (srcPaper >> 16) & 255, sg = (srcPaper >> 8) & 255, sb = srcPaper & 255;
  int top = (77 * sr + 150 * sg + 29 * sb) >> 8;
  if (top < 1) top = 255;
  for (int c = 0; c < 3; ++c) {
    const int shift = 16 - 8 * c;
    const int p = (paper >> shift) & 255, k = (ink >> shift) & 255;
    for (int y = 0; y < 256; ++y) {
      const int t = y >= top ? 255 : y * 255 / top;
      lut[c][y] = static_cast<uint8_t>(k + (p - k) * t / 255);
    }
  }
}

void LokEngine::invertPixels(uint8_t* px, int n, const uint8_t lut[3][256]) {
  for (int i = 0; i < n; ++i, px += 4) {
    const int a = px[3];
    if (a == 0) continue;
    int r = px[0], g = px[1], b = px[2];
    if (a < 255) {  // pré-multiplicado: tira o alfa, inverte, põe de volta
      r = r * 255 / a;
      g = g * 255 / a;
      b = b * 255 / a;
    }
    const int y = (77 * r + 150 * g + 29 * b) >> 8;
    // O tom fica: a diferença de cada canal para a luminosidade é somada à
    // luminosidade invertida.
    int out[3] = {lut[0][y] + r - y, lut[1][y] + g - y, lut[2][y] + b - y};
    for (int c = 0; c < 3; ++c) {
      int v = out[c] < 0 ? 0 : out[c] > 255 ? 255 : out[c];
      px[c] = static_cast<uint8_t>(a < 255 ? v * a / 255 : v);
    }
  }
}

void LokEngine::setPaperInvert(bool on, uint32_t paper, uint32_t ink, uint32_t srcPaper) {
  queue_.post([this, on, paper, ink, srcPaper] {
    invert_ = on;
    if (on) buildInvertLut(invertLut_, paper, ink, srcPaper);
  });
}

void LokEngine::shutdown() {
  queue_.post([this] {
    makeActive(nullptr);
    for (auto& d : docs_) d->doc->pClass->destroy(d->doc);
    docs_.clear();
    if (spellDoc_) spellDoc_->pClass->destroy(spellDoc_);
    spellDoc_ = nullptr;
    // kit_->destroy encerra o LibreOffice; depois dele o processo não pode
    // iniciar outro LOK. Fica para o fim do processo.
    if (kit_) kit_->pClass->destroy(kit_);
    kit_ = nullptr;
  });
  queue_.stop();
}

double LokEngine::debugTilesLuma() {
  double sum = 0;
  long n = 0;
  queue_.runSync([&] {
    for (int i = 0; i < cache_.slotCount(); ++i) {
      const TileSlot& s = cache_.slot(i);
      if (!s.assigned || s.dirty) continue;
      // Os pixels só mudam nesta thread (paintSlot): ler aqui dispensa a
      // trava da vaga.
      const uint8_t* p = s.pixels.get();
      for (int j = 0; j < kTileBytes; j += 4) {
        if (p[j + 3] == 0) continue;  // fora da página (transparente)
        sum += 0.2126 * p[j] + 0.7152 * p[j + 1] + 0.0722 * p[j + 2];
        ++n;
      }
    }
  });
  return n ? sum / n : -1;
}

std::string LokEngine::debugTiles(uint32_t paper, int tolerance) {
  std::string out;
  queue_.runSync([&] {
    for (int i = 0; i < cache_.slotCount(); ++i) {
      const TileSlot& s = cache_.slot(i);
      if (!s.assigned || s.dirty) continue;
      const int64_t ink = countInk(s.pixels.get(), kTileSize * kTileSize, paper, tolerance);
      char line[96];
      snprintf(line, sizeof line, "%d,%d,%d,%d,%lld\n", i, s.key.col, s.key.row,
               s.key.scaleMilli, static_cast<long long>(ink));
      out += line;
    }
  });
  return out;
}

void LokEngine::drain() {
  std::mutex m;
  std::condition_variable cv;
  bool done = false;
  queue_.post([&] {
    std::lock_guard<std::mutex> lock(m);
    done = true;
    cv.notify_one();
  });
  std::unique_lock<std::mutex> lock(m);
  cv.wait(lock, [&] { return done; });
}

LatencyStats LokEngine::latency() const {
  std::lock_guard<std::mutex> lock(latencyMutex_);
  LatencyStats s;
  if (samples_.empty()) return s;
  std::vector<double> v = samples_;
  std::sort(v.begin(), v.end());
  auto pct = [&](double p) {
    size_t i = static_cast<size_t>(std::ceil(p * v.size())) - 1;
    return v[std::min(i, v.size() - 1)];
  };
  s.count = v.size();
  s.p50 = pct(0.50);
  s.p95 = pct(0.95);
  s.max = v.back();
  return s;
}

void LokEngine::resetLatency() {
  std::lock_guard<std::mutex> lock(latencyMutex_);
  samples_.clear();
  keyPending_ = false;
}

// Chamado pelo LibreOffice, numa thread dele. Não pode bloquear nem tocar no
// LOK: só repassa e põe trabalho na fila.
// Os de um documento que não é o ativo são descartados (D-054): ele não
// recebe entrada, e as vagas de ladrilho são do ativo.
void LokEngine::lokCallback(int type, const char* payload, void* data) {
  auto* d = static_cast<Doc*>(data);
  if (d->engine->activeId_ != d->id) return;
  {
    std::lock_guard<std::mutex> lock(d->mutex);
    if (!d->announced) {
      d->early.emplace_back(type, payload ? payload : "");
      return;
    }
  }
  d->engine->handleCallback(type, payload ? payload : "");
}

void LokEngine::officeCallback(int type, const char* payload, void* data) {
  auto* self = static_cast<LokEngine*>(data);
  switch (type) {
    case LOK_CALLBACK_STATUS_INDICATOR_START:
    case LOK_CALLBACK_STATUS_INDICATOR_SET_VALUE:
    case LOK_CALLBACK_STATUS_INDICATOR_FINISH:
      self->sink_->onEvent(type, payload ? payload : "");
      return;
    case LOK_CALLBACK_DOCUMENT_PASSWORD:
    case LOK_CALLBACK_DOCUMENT_PASSWORD_TO_MODIFY:
      // Com o callback registrado, o motor esperaria a senha para sempre. O
      // Quill ainda não pede senhas: responde "nenhuma", e abrir falha
      // como antes (sem o callback).
      if (self->kit_) self->kit_->pClass->setDocumentPassword(self->kit_, payload, nullptr);
      return;
    default:
      return;
  }
}

void LokEngine::handleCallback(int type, const std::string& payload) {
  if (type == LOK_CALLBACK_INVALIDATE_TILES) {
    {
      std::lock_guard<std::mutex> lock(latencyMutex_);
      if (keyPending_) keyInvalidated_ = true;
    }
    queue_.post([this, payload] {
      TwipRect r;
      if (parseRect(payload, &r))
        cache_.invalidate(r);
      else
        cache_.invalidateAll();
      scheduleRender();
    });
    return;  // a UI não precisa deste: os pixels chegam pelas texturas
  }
  if (type == LOK_CALLBACK_DOCUMENT_SIZE_CHANGED) {
    queue_.post([this] { scheduleRender(); });
  }
  sink_->onEvent(type, payload);
}

void LokEngine::scheduleRender() {
  if (renderScheduled_.exchange(true)) return;
  queue_.post([this] { renderPass(); });
}

// Desenha alguns ladrilhos sujos dos visíveis e se repõe no fim da fila, para
// as teclas que chegarem no meio passarem na frente do resto da tela.
void LokEngine::renderPass() {
  renderScheduled_ = false;
  if (!doc_ || viewport_.w <= 0 || viewport_.h <= 0) return;

  // Visíveis e uma fileira de margem acima e abaixo.
  const int64_t margin = static_cast<int64_t>(tileTwips(scaleMilli_));
  TwipRect wanted{viewport_.x, std::max<int64_t>(0, viewport_.y - margin), viewport_.w,
                  viewport_.h + 2 * margin};
  std::vector<TileKey> keys = tilesCovering(wanted, scaleMilli_);
  // Primeiro os de dentro da tela, do centro para fora.
  const double t = tileTwips(scaleMilli_);
  const double cy = viewport_.y + viewport_.h / 2.0;
  auto inView = [&](const TileKey& k) { return tileRect(k).intersects(viewport_); };
  std::stable_sort(keys.begin(), keys.end(), [&](const TileKey& a, const TileKey& b) {
    bool va = inView(a), vb = inView(b);
    if (va != vb) return va;
    return std::abs((a.row + 0.5) * t - cy) < std::abs((b.row + 0.5) * t - cy);
  });

  std::vector<int> pinned;
  pinned.reserve(keys.size());
  for (const TileKey& k : keys) {
    int s = cache_.find(k);
    if (s >= 0) pinned.push_back(s);
  }

  constexpr int kBudget = 4;
  int painted = 0;
  bool remaining = false;
  for (const TileKey& k : keys) {
    int s = cache_.acquire(k, pinned);
    if (s < 0) break;  // mais visíveis que vagas: o resto fica sem ladrilho
    if (std::find(pinned.begin(), pinned.end(), s) == pinned.end()) pinned.push_back(s);
    if (cache_.slot(s).key == k && !cache_.slot(s).dirty && announced_[s]) continue;
    if (painted >= kBudget) {
      remaining = true;
      break;
    }
    paintSlot(s);
    ++painted;
  }

  if (remaining) {
    scheduleRender();
    return;
  }
  // Tela em dia: se uma tecla esperava por isso, mede.
  std::lock_guard<std::mutex> lock(latencyMutex_);
  if (keyPending_ && keyInvalidated_) {
    double ms = std::chrono::duration<double, std::milli>(Clock::now() - keyTime_).count();
    if (samples_.size() < 100000) samples_.push_back(ms);
    keyPending_ = false;
    keyInvalidated_ = false;
  }
}

void LokEngine::paintSlot(int index) {
  TileSlot& slot = cache_.slot(index);
  const TileKey key = slot.key;
  const TwipRect r = tileRect(key);
  // O LOK não pinta fora das páginas (acima da primeira, por exemplo): sem
  // limpar, sobram restos do ladrilho anterior. Transparente deixa aparecer o
  // fundo do tema por trás.
  memset(scratch_.get(), 0, kTileBytes);
  doc_->pClass->paintTile(doc_, scratch_.get(), kTileSize, kTileSize, r.x, r.y, r.w, r.h);
  {
    // O Flutter quer RGBA. O LOK no Linux costuma dar BGRA (cairo).
    std::lock_guard<std::mutex> lock(slot.mutex);
    uint8_t* dst = slot.pixels.get();
    const uint8_t* src = scratch_.get();
    if (tileMode_ == LOK_TILEMODE_BGRA) {
      for (int i = 0; i < kTileBytes; i += 4) {
        dst[i] = src[i + 2];
        dst[i + 1] = src[i + 1];
        dst[i + 2] = src[i];
        dst[i + 3] = src[i + 3];
      }
    } else {
      memcpy(dst, src, kTileBytes);
    }
    if (invert_) invertPixels(dst, kTileSize * kTileSize, invertLut_);
    slot.dirty = false;
  }
  sink_->onTileUpdated(index);
  // A UI só precisa saber quando a vaga passa a mostrar outro ladrilho. Um
  // redesenho no lugar (digitação) não gera evento: a textura basta.
  if (!announced_[index] || !(announcedKey_[index] == key)) {
    char buf[64];
    snprintf(buf, sizeof buf, "%d,%d,%d,%d", index, key.col, key.row, key.scaleMilli);
    sink_->onEvent(kEvTile, buf);
    announced_[index] = true;
    announcedKey_[index] = key;
  }
}

}  // namespace pqk
