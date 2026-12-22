// Cola entre o núcleo (core/) e o Flutter Linux.
//
// - Guarda o FlTextureRegistrar do registro do plugin.
// - Cada vaga da TileCache vira uma FlPixelBufferTexture (TileTexture).
// - Implementa a API C (quill_kit_api.h) que o Dart chama por FFI.
//
// Não há method channel: tudo passa por FFI, e as respostas voltam pelo
// ponteiro de função que o Dart dá (um NativeCallable.listener).
#include "include/psito_quill_kit/psito_quill_kit_plugin.h"
#include "include/psito_quill_kit/quill_kit_api.h"

#include <flutter_linux/flutter_linux.h>
#include <gtk/gtk.h>
#include <gtk/gtkunixprint.h>
#include <unistd.h>

#include <cstdlib>
#include <cstring>
#include <memory>
#include <string>
#include <vector>

#include "core/clipboard_bytes.h"
#include "core/file_names.h"
#include "core/font_info.h"
#include "core/lok_engine.h"
#include "core/lua_sandbox.h"
#include "core/task_queue.h"
#include "core/typewriter_sound.h"

// ---------------------------------------------------------------- textura --

G_DECLARE_FINAL_TYPE(PqkTileTexture, pqk_tile_texture, PQK, TILE_TEXTURE,
                     FlPixelBufferTexture)

struct _PqkTileTexture {
  FlPixelBufferTexture parent_instance;
  pqk::TileSlot* slot;
};

G_DEFINE_TYPE(PqkTileTexture, pqk_tile_texture, fl_pixel_buffer_texture_get_type())

// Roda na thread de raster. As texturas são populadas uma de cada vez nessa
// thread, e o upload para a GPU acontece logo depois desta chamada: um buffer
// de apoio só, compartilhado, basta. Copiar sob o mutex da vaga evita que o
// kit escreva no meio do upload.
static gboolean pqk_tile_texture_copy_pixels(FlPixelBufferTexture* texture,
                                             const uint8_t** out_buffer,
                                             uint32_t* width, uint32_t* height,
                                             GError** error) {
  static uint8_t staging[pqk::kTileBytes];
  pqk::TileSlot* slot = PQK_TILE_TEXTURE(texture)->slot;
  {
    std::lock_guard<std::mutex> lock(slot->mutex);
    memcpy(staging, slot->pixels.get(), pqk::kTileBytes);
  }
  *out_buffer = staging;
  *width = pqk::kTileSize;
  *height = pqk::kTileSize;
  return TRUE;
}

static void pqk_tile_texture_class_init(PqkTileTextureClass* klass) {
  FL_PIXEL_BUFFER_TEXTURE_CLASS(klass)->copy_pixels = pqk_tile_texture_copy_pixels;
}

static void pqk_tile_texture_init(PqkTileTexture* self) {}

// ------------------------------------------------------------------ estado --

namespace {

FlTextureRegistrar* g_registrar = nullptr;
FlView* g_view = nullptr;

class Kit : public pqk::EngineSink {
 public:
  Kit(int slots, pqk_event_fn fn) : fn_(fn), engine_(this, slots), lua_("pqk-lua") {
    for (int i = 0; i < slots; ++i) {
      auto* t = PQK_TILE_TEXTURE(g_object_new(pqk_tile_texture_get_type(), nullptr));
      t->slot = &engine_.tiles().slot(i);
      textures_.push_back(t);
      if (g_registrar) fl_texture_registrar_register_texture(g_registrar, FL_TEXTURE(t));
      ids_.push_back(g_registrar ? fl_texture_get_id(FL_TEXTURE(t)) : -1);
    }
  }

  ~Kit() override {
    lua_.stop();
    engine_.shutdown();
    for (auto* t : textures_) {
      if (g_registrar) fl_texture_registrar_unregister_texture(g_registrar, FL_TEXTURE(t));
      g_object_unref(t);
    }
  }

  void onEvent(int32_t type, const std::string& payload) override {
    if (fn_) fn_(type, strdup(payload.c_str()));
  }

  void onTileUpdated(int slot) override {
    if (g_registrar)
      fl_texture_registrar_mark_texture_frame_available(g_registrar,
                                                        FL_TEXTURE(textures_[slot]));
  }

  pqk::LokEngine& engine() { return engine_; }
  pqk::TaskQueue& lua() { return lua_; }
  int64_t textureId(int slot) const {
    return slot >= 0 && slot < static_cast<int>(ids_.size()) ? ids_[slot] : -1;
  }
  int slots() const { return static_cast<int>(ids_.size()); }

 private:
  pqk_event_fn fn_;
  pqk::LokEngine engine_;
  pqk::TaskQueue lua_;
  std::vector<PqkTileTexture*> textures_;
  std::vector<int64_t> ids_;
};

std::unique_ptr<Kit> g_kit;

// Muda a cada pqk_init e pqk_shutdown: uma resposta da área de
// transferência pedida a um kit que já foi desligado não chega ao seguinte.
unsigned g_kitGeneration = 0;
// A área do sistema ao desligar (D-099, mais abaixo).
gboolean dropClipboardOnMain(gpointer);

// Os sons da máquina de escrever (D-095): só existe depois do primeiro ligar.
std::unique_ptr<pqk::sound::Player> g_sound;

std::string str(const char* s) { return s ? s : ""; }

std::string jsonEscape(const std::string& s) {
  std::string out;
  for (char c : s) {
    if (c == '"' || c == '\\') out += '\\';
    if (c == '\n') {
      out += "\\n";
      continue;
    }
    out += c;
  }
  return out;
}

}  // namespace

// ------------------------------------------------------------------ API C --

extern "C" {

int32_t pqk_init(const char* install_path, const char* profile_url, int32_t tile_slots,
                 pqk_event_fn on_event) {
  if (g_kit) return 1;
  ++g_kitGeneration;
  g_kit = std::make_unique<Kit>(tile_slots, on_event);
  g_kit->engine().init(str(install_path), str(profile_url));
  return 0;
}

void pqk_shutdown(void) {
  // As leituras da área que ainda não voltaram ficam sem resposta: o Dart
  // responde "vazio" a elas ao desligar (KitSystemClipboard).
  ++g_kitGeneration;
  g_kit.reset();
  if (g_view) g_idle_add_full(G_PRIORITY_DEFAULT_IDLE, dropClipboardOnMain, nullptr, nullptr);
  g_sound.reset();
}

void pqk_sound_set(bool enabled, double volume, const char* samples_dir) {
  if (!g_sound) {
    if (!enabled || !samples_dir) return;
    g_sound = std::make_unique<pqk::sound::Player>(pqk::sound::pulseSink(), samples_dir);
  }
  g_sound->setEnabled(enabled, volume);
}
void pqk_sound_play(int32_t kind) {
  if (g_sound && kind >= PQK_SOUND_KEY && kind <= PQK_SOUND_BELL) g_sound->play(static_cast<pqk::sound::Kind>(kind));
}

int64_t pqk_tile_texture_id(int32_t slot) { return g_kit ? g_kit->textureId(slot) : -1; }
int32_t pqk_tile_slots(void) { return g_kit ? g_kit->slots() : 0; }
int32_t pqk_tile_size(void) { return pqk::kTileSize; }

void pqk_open(const char* path) {
  if (g_kit) g_kit->engine().open(str(path));
}
void pqk_activate(int32_t id) {
  if (g_kit) g_kit->engine().activate(id);
}
void pqk_close(void) {
  if (g_kit) g_kit->engine().close();
}
void pqk_close_document(int32_t id) {
  if (g_kit) g_kit->engine().closeDocument(id);
}
void pqk_set_viewport(int32_t scale_milli, int64_t x, int64_t y, int64_t w, int64_t h) {
  if (g_kit) g_kit->engine().setViewport(scale_milli, {x, y, w, h});
}
void pqk_repaint_all(void) {
  if (g_kit) g_kit->engine().repaintAll();
}
void pqk_set_paper_invert(bool on, uint32_t paper, uint32_t ink, uint32_t src_paper) {
  if (g_kit) g_kit->engine().setPaperInvert(on, paper, ink, src_paper);
}
void pqk_set_accessibility(bool on) {
  if (g_kit) g_kit->engine().setAccessibility(on);
}
void pqk_set_author(const char* name) {
  if (g_kit && name) g_kit->engine().setAuthor(name);
}
void pqk_prepare_environment(void) { pqk::LokEngine::prepareEnvironment(); }
void pqk_preload_spelling(const char* path) {
  if (g_kit && path) g_kit->engine().preloadSpelling(path);
}
void pqk_convert(int32_t id, const char* src, const char* dst, const char* format,
                 const char* options, int32_t flags) {
  if (g_kit && src && dst && format)
    g_kit->engine().convert(id, src, dst, format, options ? options : "", flags);
}
void pqk_convert_with(int32_t id, const char* src, const char* dst, const char* format,
                      const char* command, const char* args) {
  if (g_kit && src && dst && format && command)
    g_kit->engine().convert(id, src, dst, format, "", 0, command, args ? args : "");
}
void pqk_post_key(int32_t type, int32_t char_code, int32_t key_code) {
  if (g_kit) g_kit->engine().postKey(type, char_code, key_code);
}
void pqk_post_mouse(int32_t type, int32_t x, int32_t y, int32_t count, int32_t buttons,
                    int32_t modifier) {
  if (g_kit) g_kit->engine().postMouse(type, x, y, count, buttons, modifier);
}
void pqk_uno(const char* command, const char* args_json) {
  if (g_kit) g_kit->engine().uno(str(command), str(args_json));
}
void pqk_save_as(const char* path, const char* format, const char* options) {
  if (g_kit) g_kit->engine().saveAs(str(path), str(format), str(options));
}
void pqk_command_values(const char* command) {
  if (g_kit) g_kit->engine().commandValues(str(command));
}

void pqk_ext_text_input(int32_t type, const char* text) {
  if (g_kit) g_kit->engine().extTextInput(type, str(text));
}
void pqk_text_selection(const char* mime) {
  if (g_kit) g_kit->engine().textSelection(str(mime));
}
void pqk_set_graphic_selection(int32_t type, int32_t x, int32_t y) {
  if (g_kit) g_kit->engine().setGraphicSelection(type, x, y);
}
void pqk_paste(const char* mime, const char* data) {
  if (g_kit) g_kit->engine().paste(str(mime), str(data));
}
void pqk_trim_memory(int32_t target) {
  if (g_kit) g_kit->engine().trimMemory(target);
}

void pqk_set_window_title(const char* title) {
  if (!g_view) return;
  // O GTK só pode ser tocado na thread principal: a chamada vai pelo laço.
  g_idle_add_full(G_PRIORITY_DEFAULT_IDLE,
                  [](gpointer data) -> gboolean {
                    char* t = static_cast<char*>(data);
                    GtkWidget* top = gtk_widget_get_toplevel(GTK_WIDGET(g_view));
                    if (GTK_IS_WINDOW(top)) gtk_window_set_title(GTK_WINDOW(top), t);
                    return G_SOURCE_REMOVE;
                  },
                  g_strdup(str(title).c_str()), g_free);
}

void pqk_lua_run(const char* source, const char* chunk_name, int64_t memory_limit,
                 int64_t instruction_limit) {
  if (!g_kit) return;
  Kit* kit = g_kit.get();
  std::string src = str(source), name = str(chunk_name);
  kit->lua().post([kit, src, name, memory_limit, instruction_limit] {
    pqk::LuaSandbox sb(static_cast<size_t>(memory_limit),
                       static_cast<uint64_t>(instruction_limit),
                       [kit](const std::string& s) { kit->onEvent(PQK_EVENT_LUA_LOG, s); });
    pqk::LuaResult r = sb.run(src, name);
    kit->onEvent(PQK_EVENT_LUA_DONE,
                 r.ok ? "{\"ok\":true}"
                      : "{\"ok\":false,\"error\":\"" + jsonEscape(r.error) + "\"}");
  });
}

int64_t pqk_resident_bytes(void) { return pqk::residentBytes(); }

int32_t pqk_key_latency(int64_t* p50_us, int64_t* p95_us, int64_t* max_us) {
  if (!g_kit) return 0;
  pqk::LatencyStats s = g_kit->engine().latency();
  if (p50_us) *p50_us = static_cast<int64_t>(s.p50 * 1000);
  if (p95_us) *p95_us = static_cast<int64_t>(s.p95 * 1000);
  if (max_us) *max_us = static_cast<int64_t>(s.max * 1000);
  return static_cast<int32_t>(s.count);
}

void pqk_reset_key_latency(void) {
  if (g_kit) g_kit->engine().resetLatency();
}

double pqk_debug_tiles_luma(void) { return g_kit ? g_kit->engine().debugTilesLuma() : -1; }

char* pqk_debug_tiles(uint32_t paper, int32_t tolerance) {
  return strdup(g_kit ? g_kit->engine().debugTiles(paper, tolerance).c_str() : "");
}

namespace {

struct PrintJob {
  std::string path, title;
};

void printed(const char* result, PrintJob* job) {
  unlink(job->path.c_str());
  if (g_kit) g_kit->onEvent(PQK_EVENT_PRINTED, result);
  delete job;
}

void onPrintSent(GtkPrintJob*, gpointer data, const GError* error) {
  auto* job = static_cast<PrintJob*>(data);
  printed(error ? (std::string("erro\n") + error->message).c_str() : "ok", job);
}

void onPrintResponse(GtkDialog* dialog, gint response, gpointer data) {
  auto* job = static_cast<PrintJob*>(data);
  auto* unix_dialog = GTK_PRINT_UNIX_DIALOG(dialog);
  if (response != GTK_RESPONSE_OK) {
    gtk_widget_destroy(GTK_WIDGET(dialog));
    printed("cancelado", job);
    return;
  }
  GtkPrinter* printer = gtk_print_unix_dialog_get_selected_printer(unix_dialog);
  GtkPrintSettings* settings = gtk_print_unix_dialog_get_settings(unix_dialog);
  GtkPageSetup* setup = gtk_print_unix_dialog_get_page_setup(unix_dialog);
  if (!printer || !gtk_printer_accepts_pdf(printer)) {
    g_object_unref(settings);
    gtk_widget_destroy(GTK_WIDGET(dialog));
    printed("erro\nsem-pdf", job);
    return;
  }
  GtkPrintJob* pj = gtk_print_job_new(job->title.c_str(), printer, settings, setup);
  g_object_unref(settings);
  gtk_widget_destroy(GTK_WIDGET(dialog));
  GError* error = nullptr;
  if (!gtk_print_job_set_source_file(pj, job->path.c_str(), &error)) {
    std::string msg = std::string("erro\n") + (error ? error->message : "");
    if (error) g_error_free(error);
    g_object_unref(pj);
    printed(msg.c_str(), job);
    return;
  }
  // O GTK guarda uma referência até o fim do envio.
  gtk_print_job_send(pj, onPrintSent, job, nullptr);
  g_object_unref(pj);
}

}  // namespace

void pqk_print_pdf(const char* pdf_path, const char* title) {
  auto* job = new PrintJob{str(pdf_path), str(title)};
  if (!g_view) {
    printed("erro\nsem-janela", job);
    return;
  }
  // O GTK só na thread principal; a janela não bloqueia (a resposta é um sinal).
  g_idle_add_full(G_PRIORITY_DEFAULT_IDLE,
                  [](gpointer data) -> gboolean {
                    auto* job = static_cast<PrintJob*>(data);
                    GtkWidget* top = gtk_widget_get_toplevel(GTK_WIDGET(g_view));
                    GtkWidget* dialog =
                        gtk_print_unix_dialog_new(job->title.c_str(), GTK_IS_WINDOW(top) ? GTK_WINDOW(top) : nullptr);
                    gtk_print_unix_dialog_set_manual_capabilities(
                        GTK_PRINT_UNIX_DIALOG(dialog),
                        static_cast<GtkPrintCapabilities>(GTK_PRINT_CAPABILITY_COPIES | GTK_PRINT_CAPABILITY_COLLATE |
                                                          GTK_PRINT_CAPABILITY_REVERSE | GTK_PRINT_CAPABILITY_PAGE_SET));
                    gtk_window_set_modal(GTK_WINDOW(dialog), TRUE);
                    g_signal_connect(dialog, "response", G_CALLBACK(onPrintResponse), job);
                    gtk_widget_show(dialog);
                    return G_SOURCE_REMOVE;
                  },
                  job, nullptr);
}

// ------------------------------------------- a janela de salvar (D-096) --

namespace {

// Um "Salvar como" aberto. É do GTK enquanto a janela existe, e o "destroy"
// dela o apaga: um lugar só, seja pela resposta, seja pela janela destruída
// sem resposta.
struct SaveDialogJob {
  std::string title, folder, name, accept, cancel;
  std::vector<std::string> labels, extensions;  // os filtros, na ordem
  std::vector<GtkFileFilter*> filters;          // do GTK (o seletor os guarda)
  bool answered = false;
};

void savePicked(const std::string& payload) {
  if (g_kit) g_kit->onEvent(PQK_EVENT_SAVE_PICKED, payload);
}

// "rótulo\textensão\n...": uma linha estragada (sem o tab) é ignorada.
void parseFilters(const std::string& text, SaveDialogJob* job) {
  size_t start = 0;
  while (start < text.size()) {
    size_t end = text.find('\n', start);
    if (end == std::string::npos) end = text.size();
    const std::string line = text.substr(start, end - start);
    const size_t tab = line.find('\t');
    if (tab != std::string::npos && tab + 1 < line.size()) {
      job->labels.push_back(line.substr(0, tab));
      job->extensions.push_back(line.substr(tab + 1));
    }
    start = end + 1;
  }
}

int filterIndex(const SaveDialogJob* job, GtkFileFilter* filter) {
  for (size_t i = 0; i < job->filters.size(); ++i) {
    if (job->filters[i] == filter) return static_cast<int>(i);
  }
  return -1;
}

// O GTK não troca a extensão quando o filtro muda: o Quill troca.
void onSaveFilterChanged(GObject* chooser, GParamSpec*, gpointer data) {
  auto* job = static_cast<SaveDialogJob*>(data);
  const int index = filterIndex(job, gtk_file_chooser_get_filter(GTK_FILE_CHOOSER(chooser)));
  if (index < 0) return;
  gchar* current = gtk_file_chooser_get_current_name(GTK_FILE_CHOOSER(chooser));
  if (!current) return;
  const std::string next = pqk::replaceExtension(current, job->extensions[index], job->extensions);
  g_free(current);
  gtk_file_chooser_set_current_name(GTK_FILE_CHOOSER(chooser), next.c_str());
}

void onSaveResponse(GtkDialog* dialog, gint response, gpointer data) {
  auto* job = static_cast<SaveDialogJob*>(data);
  std::string payload;
  if (response == GTK_RESPONSE_ACCEPT) {
    gchar* path = gtk_file_chooser_get_filename(GTK_FILE_CHOOSER(dialog));
    // O GTK devolve o nome como está no disco; o Dart lê o evento em UTF-8
    // (e o motor só recebe UTF-8). Um nome que não converte conta como
    // cancelar, em vez de quebrar a leitura do evento.
    gchar* utf8 = path ? g_filename_to_utf8(path, -1, nullptr, nullptr, nullptr) : nullptr;
    const int index = filterIndex(job, gtk_file_chooser_get_filter(GTK_FILE_CHOOSER(dialog)));
    if (utf8) payload = std::to_string(index) + "\n" + utf8;
    g_free(utf8);
    g_free(path);
  }
  job->answered = true;
  savePicked(payload);
  gtk_widget_destroy(GTK_WIDGET(dialog));  // o "destroy" apaga o job
}

void onSaveDestroyed(GtkWidget* dialog, gpointer data) {
  auto* job = static_cast<SaveDialogJob*>(data);
  g_signal_handlers_disconnect_by_data(dialog, job);
  // Destruída sem resposta (a janela do app fechou): conta como cancelar.
  if (!job->answered) savePicked("");
  delete job;
}

gboolean showSaveDialog(gpointer data) {
  auto* job = static_cast<SaveDialogJob*>(data);
  if (!g_view) {
    savePicked("");
    delete job;
    return G_SOURCE_REMOVE;
  }
  GtkWidget* top = gtk_widget_get_toplevel(GTK_WIDGET(g_view));
  GtkWidget* dialog = gtk_file_chooser_dialog_new(
      job->title.c_str(), GTK_IS_WINDOW(top) ? GTK_WINDOW(top) : nullptr, GTK_FILE_CHOOSER_ACTION_SAVE,
      job->cancel.c_str(), GTK_RESPONSE_CANCEL, job->accept.c_str(), GTK_RESPONSE_ACCEPT, nullptr);
  auto* chooser = GTK_FILE_CHOOSER(dialog);
  gtk_dialog_set_default_response(GTK_DIALOG(dialog), GTK_RESPONSE_ACCEPT);
  gtk_file_chooser_set_do_overwrite_confirmation(chooser, TRUE);
  if (!job->folder.empty()) gtk_file_chooser_set_current_folder(chooser, job->folder.c_str());
  // O filtro da extensão do nome começa escolhido.
  const size_t dot = job->name.rfind('.');
  const std::string nameExt = dot == std::string::npos ? "" : job->name.substr(dot + 1);
  GtkFileFilter* chosen = nullptr;
  for (size_t i = 0; i < job->extensions.size(); ++i) {
    const std::string& ext = job->extensions[i];
    GtkFileFilter* f = gtk_file_filter_new();
    gtk_file_filter_set_name(f, job->labels[i].c_str());
    gtk_file_filter_add_pattern(f, ("*." + ext).c_str());
    std::string upper = ext;
    for (char& c : upper) c = static_cast<char>(g_ascii_toupper(c));
    gtk_file_filter_add_pattern(f, ("*." + upper).c_str());
    gtk_file_chooser_add_filter(chooser, f);
    job->filters.push_back(f);
    if (!chosen && g_ascii_strcasecmp(nameExt.c_str(), ext.c_str()) == 0) chosen = f;
  }
  if (chosen) gtk_file_chooser_set_filter(chooser, chosen);
  gtk_file_chooser_set_current_name(chooser, job->name.c_str());
  gtk_window_set_modal(GTK_WINDOW(dialog), TRUE);
  g_signal_connect(dialog, "notify::filter", G_CALLBACK(onSaveFilterChanged), job);
  g_signal_connect(dialog, "response", G_CALLBACK(onSaveResponse), job);
  g_signal_connect(dialog, "destroy", G_CALLBACK(onSaveDestroyed), job);
  gtk_widget_show(dialog);
  return G_SOURCE_REMOVE;
}

}  // namespace

void pqk_pick_save(const char* title, const char* folder, const char* name, const char* filters,
                   const char* accept_label, const char* cancel_label) {
  auto* job = new SaveDialogJob{str(title), str(folder), str(name), str(accept_label), str(cancel_label)};
  parseFilters(str(filters), job);
  // O GTK só na thread principal; a janela não bloqueia (a resposta é um sinal).
  g_idle_add_full(G_PRIORITY_DEFAULT_IDLE, showSaveDialog, job, nullptr);
}

// ----------------------------- a área de transferência do sistema (D-099) --
//
// Quando o Quill copia, o plugin é o dono da área (GtkClipboard), com o HTML
// e o texto da seleção, lidos do motor na hora de copiar. Ao colar, o dono
// decide: o Quill (a macro Colar, no Dart) ou outro programa (o formato mais
// rico que ele oferece). Tudo o que é GTK roda na thread principal; o
// pedido passa antes pela fila do kit, para um colar logo depois de um
// copiar ler a cópia nova (as duas filas são FIFO: o kit e o g_idle).

namespace {

// A cópia do Quill na área. Só a thread principal lê e escreve; existe só
// enquanto o Quill é o dono (o clear_func a solta quando outro programa
// copia).
struct QuillClip {
  std::string html, text;
};
std::unique_ptr<QuillClip> g_clip;

// O dono das cópias do Quill: um objeto só, para perguntar ao GTK "a área
// ainda é nossa?" sem comparar o texto.
GObject* clipboardOwner() {
  static GObject* owner = G_OBJECT(g_object_new(G_TYPE_OBJECT, nullptr));
  return owner;
}

enum ClipboardInfo : guint { kInfoHtml = 1, kInfoText = 2 };
constexpr const char* kPlainMime = "text/plain;charset=utf-8";

GtkClipboard* systemClipboard() {
  return g_view ? gtk_widget_get_clipboard(GTK_WIDGET(g_view), GDK_SELECTION_CLIPBOARD) : nullptr;
}

// Um pedido de leitura: vive da fila do kit até a resposta do GTK, e é
// apagado em clipboardReply (um lugar só).
struct ClipboardReadJob {
  bool rich;
  unsigned generation;
  std::string mime;  // o alvo pedido ao dono
};

void clipboardReply(ClipboardReadJob* job, const char* origin, const std::string& mime,
                    const std::string& data) {
  if (g_kit && job->generation == g_kitGeneration)
    g_kit->onEvent(PQK_EVENT_CLIPBOARD_READ, std::string(origin) + "\n" + mime + "\n" + data);
  delete job;
}

void onClipboardText(GtkClipboard*, const gchar* text, gpointer data) {
  auto* job = static_cast<ClipboardReadJob*>(data);
  if (text && *text)
    clipboardReply(job, "fora", kPlainMime, text);
  else
    clipboardReply(job, "vazio", "", "");
}

void onClipboardContents(GtkClipboard* clipboard, GtkSelectionData* selection, gpointer data) {
  auto* job = static_cast<ClipboardReadJob*>(data);
  const gint length = selection ? gtk_selection_data_get_length(selection) : -1;
  if (length <= 0) {
    // O dono anunciou o formato e não o entregou: o texto ainda serve.
    gtk_clipboard_request_text(clipboard, onClipboardText, job);
    return;
  }
  const auto* bytes = reinterpret_cast<const char*>(gtk_selection_data_get_data(selection));
  clipboardReply(job, "fora", job->mime, pqk::clipboardToUtf8(std::string(bytes, length)));
}

void onClipboardTargets(GtkClipboard* clipboard, GdkAtom* atoms, gint count, gpointer data) {
  auto* job = static_cast<ClipboardReadJob*>(data);
  if (job->rich) {
    std::vector<std::string> offered;
    for (gint i = 0; i < count; ++i) {
      gchar* name = gdk_atom_name(atoms[i]);
      offered.emplace_back(name);
      g_free(name);
    }
    job->mime = pqk::pickRichTarget(offered);
    if (!job->mime.empty()) {
      gtk_clipboard_request_contents(clipboard, gdk_atom_intern(job->mime.c_str(), FALSE),
                                     onClipboardContents, job);
      return;
    }
  }
  if (count > 0 && gtk_targets_include_text(atoms, count))
    gtk_clipboard_request_text(clipboard, onClipboardText, job);
  else
    clipboardReply(job, "vazio", "", "");
}

gboolean readClipboardOnMain(gpointer data) {
  auto* job = static_cast<ClipboardReadJob*>(data);
  GtkClipboard* clipboard = systemClipboard();
  if (!clipboard) {
    clipboardReply(job, "vazio", "", "");
  } else if (g_clip && gtk_clipboard_get_owner(clipboard) == clipboardOwner()) {
    clipboardReply(job, "quill", kPlainMime, g_clip->text);
  } else {
    gtk_clipboard_request_targets(clipboard, onClipboardTargets, job);
  }
  return G_SOURCE_REMOVE;
}

// O GTK pede um formato da cópia do Quill (outro programa colando, ou o
// gerenciador da área guardando antes de o Quill fechar).
void provideQuillClip(GtkClipboard*, GtkSelectionData* selection, guint info, gpointer) {
  if (!g_clip) return;
  if (info == kInfoHtml) {
    gtk_selection_data_set(selection, gtk_selection_data_get_target(selection), 8,
                           reinterpret_cast<const guchar*>(g_clip->html.data()),
                           static_cast<gint>(g_clip->html.size()));
  } else {
    gtk_selection_data_set_text(selection, g_clip->text.c_str(), static_cast<gint>(g_clip->text.size()));
  }
}

// Outro programa tomou a área: a cópia do Quill sai da memória.
void releaseQuillClip(GtkClipboard*, gpointer) { g_clip.reset(); }

struct ClipboardCopyJob {
  QuillClip clip;
  unsigned generation;
};

gboolean takeClipboardOnMain(gpointer data) {
  std::unique_ptr<ClipboardCopyJob> job(static_cast<ClipboardCopyJob*>(data));
  GtkClipboard* clipboard = systemClipboard();
  // Sem documento ou sem seleção, a área fica como estava.
  if (!clipboard || job->generation != g_kitGeneration ||
      (job->clip.html.empty() && job->clip.text.empty()))
    return G_SOURCE_REMOVE;
  GtkTargetList* list = gtk_target_list_new(nullptr, 0);
  gtk_target_list_add(list, gdk_atom_intern_static_string("text/html"), 0, kInfoHtml);
  gtk_target_list_add_text_targets(list, kInfoText);
  gint count = 0;
  GtkTargetEntry* table = gtk_target_table_new_from_list(list, &count);
  // Já sendo o dono, o GTK não chama o releaseQuillClip: a cópia nova entra
  // depois, e a velha sai pelo unique_ptr.
  if (gtk_clipboard_set_with_owner(clipboard, table, count, provideQuillClip, releaseQuillClip,
                                   clipboardOwner())) {
    g_clip = std::make_unique<QuillClip>(std::move(job->clip));
    // O gerenciador da área (se houver) guarda a cópia quando o Quill fecha:
    // o GtkApplication chama o gtk_clipboard_store ao sair.
    gtk_clipboard_set_can_store(clipboard, nullptr, 0);
  }
  gtk_target_table_free(table, count);
  gtk_target_list_unref(list);
  return G_SOURCE_REMOVE;
}

// Só os testes: o conteúdo de "outro programa".
struct ForeignClip {
  std::string mime, data;
  unsigned generation;
};

void provideForeignClip(GtkClipboard*, GtkSelectionData* selection, guint info, gpointer data) {
  auto* clip = static_cast<ForeignClip*>(data);
  if (info == kInfoHtml) {
    gtk_selection_data_set(selection, gtk_selection_data_get_target(selection), 8,
                           reinterpret_cast<const guchar*>(clip->data.data()), static_cast<gint>(clip->data.size()));
  } else {
    gtk_selection_data_set_text(selection, clip->data.c_str(), static_cast<gint>(clip->data.size()));
  }
}

void releaseForeignClip(GtkClipboard*, gpointer data) { delete static_cast<ForeignClip*>(data); }

gboolean offerForeignOnMain(gpointer data) {
  auto* clip = static_cast<ForeignClip*>(data);
  GtkClipboard* clipboard = systemClipboard();
  if (!clipboard || clip->generation != g_kitGeneration) {
    delete clip;
    return G_SOURCE_REMOVE;
  }
  GtkTargetList* list = gtk_target_list_new(nullptr, 0);
  if (clip->mime.rfind("text/plain", 0) == 0)
    gtk_target_list_add_text_targets(list, kInfoText);
  else
    gtk_target_list_add(list, gdk_atom_intern(clip->mime.c_str(), FALSE), 0, kInfoHtml);
  gint count = 0;
  GtkTargetEntry* table = gtk_target_table_new_from_list(list, &count);
  // Sem dono (set_with_data): para o Quill, é outro programa.
  if (!gtk_clipboard_set_with_data(clipboard, table, count, provideForeignClip, releaseForeignClip, clip))
    delete clip;
  gtk_target_table_free(table, count);
  gtk_target_list_unref(list);
  return G_SOURCE_REMOVE;
}

// O desligar (pqk_shutdown): a cópia do Quill sai da memória e a área fica
// vazia, em vez de ter um dono que não responde mais.
gboolean dropClipboardOnMain(gpointer) {
  GtkClipboard* clipboard = systemClipboard();
  if (clipboard && gtk_clipboard_get_owner(clipboard) == clipboardOwner()) gtk_clipboard_clear(clipboard);
  g_clip.reset();
  return G_SOURCE_REMOVE;
}

}  // namespace

void pqk_clipboard_copy(void) {
  if (!g_kit) return;
  const unsigned generation = g_kitGeneration;
  g_kit->engine().copySelection([generation](std::string html, std::string text) {
    g_idle_add_full(G_PRIORITY_DEFAULT_IDLE, takeClipboardOnMain,
                    new ClipboardCopyJob{{std::move(html), std::move(text)}, generation}, nullptr);
  });
}

bool pqk_clipboard_read(bool rich) {
  if (!g_kit) return false;
  // O pedido só vira um ponteiro solto quando sai da fila do kit: se o kit
  // desligar antes, a tarefa que não rodou o leva junto.
  const unsigned generation = g_kitGeneration;
  g_kit->engine().enqueue([rich, generation] {
    g_idle_add_full(G_PRIORITY_DEFAULT_IDLE, readClipboardOnMain,
                    new ClipboardReadJob{rich, generation, ""}, nullptr);
  });
  return true;
}

void pqk_debug_clipboard_offer(const char* mime, const char* data) {
  if (!g_kit) return;
  const unsigned generation = g_kitGeneration;
  g_kit->engine().enqueue([m = str(mime), d = str(data), generation] {
    g_idle_add_full(G_PRIORITY_DEFAULT_IDLE, offerForeignOnMain, new ForeignClip{m, d, generation},
                    nullptr);
  });
}

void pqk_set_fullscreen(int32_t on) {
  if (!g_view) return;
  g_idle_add_full(G_PRIORITY_DEFAULT_IDLE,
                  [](gpointer data) -> gboolean {
                    GtkWidget* top = gtk_widget_get_toplevel(GTK_WIDGET(g_view));
                    if (GTK_IS_WINDOW(top)) {
                      if (GPOINTER_TO_INT(data))
                        gtk_window_fullscreen(GTK_WINDOW(top));
                      else
                        gtk_window_unfullscreen(GTK_WINDOW(top));
                    }
                    return G_SOURCE_REMOVE;
                  },
                  GINT_TO_POINTER(on ? 1 : 0), nullptr);
}

char* pqk_font_classes(const char* families_by_line) {
  return strdup(pqk::classifyFonts(str(families_by_line)).c_str());
}

void pqk_free_string(char* s) { free(s); }

}  // extern "C"

// --------------------------------------------------------------- registro --

void psito_quill_kit_plugin_register_with_registrar(FlPluginRegistrar* registrar) {
  g_registrar = fl_plugin_registrar_get_texture_registrar(registrar);
  g_object_ref(g_registrar);
  g_view = fl_plugin_registrar_get_view(registrar);
}
