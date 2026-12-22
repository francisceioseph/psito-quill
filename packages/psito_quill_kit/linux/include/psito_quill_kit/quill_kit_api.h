// API C do psito_quill_kit, chamada pelo Dart por dart:ffi.
//
// Os bindings Dart deste arquivo (e dos enums do LibreOfficeKitEnums.h) são
// gerados pelo ffigen: `dart run ffigen` em packages/psito_quill_kit.
//
// Regras:
// - Tudo é assíncrono: as funções só põem uma tarefa na fila do kit e voltam.
//   Os resultados chegam pelo pqk_event_fn, de qualquer thread (no Dart, um
//   NativeCallable.listener devolve na thread da UI).
// - O payload de cada evento é alocado aqui e fica com o Dart, que o devolve
//   com pqk_free_string depois de ler.
// - O Dart nunca chama o LibreOfficeKit direto: o LOK não é thread-safe, e só
//   a thread do kit fala com ele.
#ifndef PSITO_QUILL_KIT_API_H_
#define PSITO_QUILL_KIT_API_H_

#include <stdbool.h>
#include <stdint.h>

#ifdef FLUTTER_PLUGIN_IMPL
#define PQK_EXPORT __attribute__((visibility("default")))
#else
#define PQK_EXPORT
#endif

#ifdef __cplusplus
extern "C" {
#endif

// Eventos próprios do kit. Os do LOK (LOK_CALLBACK_*) chegam com o número
// original, abaixo de 10000.
enum PqkEvent {
  PQK_EVENT_READY = 10000,         // payload: versão do LibreOffice (JSON)
  PQK_EVENT_INIT_FAILED = 10001,
  PQK_EVENT_OPENED = 10002,        // payload: {"id":n,"width":tw,"height":tw,"parts":n}
  PQK_EVENT_OPEN_FAILED = 10003,
  PQK_EVENT_TILE = 10004,          // payload: "vaga,coluna,linha,escalaMilli"
  PQK_EVENT_SAVED = 10005,
  PQK_EVENT_SAVE_FAILED = 10006,
  PQK_EVENT_CLOSED = 10007,        // payload: o número do documento
  PQK_EVENT_COMMAND_VALUES = 10008, // payload: "comando\n" + JSON
  PQK_EVENT_TEXT_SELECTION = 10009, // payload: "mime\n" + texto
  PQK_EVENT_ACTIVATED = 10010,     // payload: {"id":n,"width":tw,"height":tw,"parts":n}
  PQK_EVENT_CONVERTED = 10011,     // payload: {"id":n,"ok":bool,"error":"..."}
  PQK_EVENT_PRINTED = 10012,       // payload: "ok", "cancelado" ou "erro\n<mensagem>"
  PQK_EVENT_SAVE_PICKED = 10013,   // payload: "" (cancelou) ou "<índice do filtro>\n<caminho>"
  // A resposta de um pqk_clipboard_read: "<origem>\n<mime>\n<dados>". A
  // origem é "quill" (o Quill é o dono: os dados são o texto da cópia),
  // "fora" (outro programa: o mime é text/html, text/rtf ou
  // text/plain;charset=utf-8, e os dados vêm em UTF-8) ou "vazio" (o mime
  // e os dados vazios). Os dados podem ter quebras de linha.
  PQK_EVENT_CLIPBOARD_READ = 10014,
  PQK_EVENT_LUA_LOG = 10100,
  PQK_EVENT_LUA_DONE = 10101,      // payload: {"ok":true} ou {"ok":false,"error":"..."}
};

typedef void (*pqk_event_fn)(int32_t type, char* payload);

// Liga o motor. `tile_slots` vagas de 256×256 (256 KB cada) viram texturas.
// Devolve 0 se começou (o fim chega como READY ou INIT_FAILED).
PQK_EXPORT int32_t pqk_init(const char* install_path, const char* profile_url,
                            int32_t tile_slots, pqk_event_fn on_event);
PQK_EXPORT void pqk_shutdown(void);

// Id da textura do Flutter da vaga, ou -1.
PQK_EXPORT int64_t pqk_tile_texture_id(int32_t slot);
PQK_EXPORT int32_t pqk_tile_slots(void);
PQK_EXPORT int32_t pqk_tile_size(void);

// Vários documentos abertos, um ativo (D-054); as outras chamadas vão ao ativo.
// pqk_open abre mais um e o ativa ("" ou NULL: um documento vazio).
PQK_EXPORT void pqk_open(const char* path);
// Troca o ativo pelo número que veio no OPENED.
PQK_EXPORT void pqk_activate(int32_t id);
// Fecha o ativo, ou um pelo número.
PQK_EXPORT void pqk_close(void);
PQK_EXPORT void pqk_close_document(int32_t id);
// Área visível em twips, e a escala (pixels físicos por pixel lógico × zoom) × 1000.
PQK_EXPORT void pqk_set_viewport(int32_t scale_milli, int64_t x, int64_t y, int64_t w,
                                 int64_t h);
PQK_EXPORT void pqk_repaint_all(void);
// O papel escuro (D-074): com `on`, cada ladrilho tem a luminosidade
// invertida, com o tom mantido. O papel claro do motor (`src_paper`, 0xRRGGBB)
// vira `paper`, e o preto vira `ink`. Vale para os ladrilhos pintados depois:
// chame o pqk_repaint_all em seguida.
// Imprimir (D-076): a janela de impressão do GTK, e o PDF [pdf_path] vai à
// impressora escolhida. Volta logo; a resposta vem em PQK_EVENT_PRINTED, e o
// arquivo é apagado no fim (ele tem o texto do livro).
PQK_EXPORT void pqk_print_pdf(const char* pdf_path, const char* title);
// "Salvar como" (D-096): a janela de salvar do GTK. [filters] é
// "rótulo\textensão\n..." na ordem; o filtro da extensão de [name] começa
// escolhido, e trocar o filtro troca a extensão do nome no campo. Volta logo;
// a resposta vem em PQK_EVENT_SAVE_PICKED.
PQK_EXPORT void pqk_pick_save(const char* title, const char* folder, const char* name,
                              const char* filters, const char* accept_label,
                              const char* cancel_label);
PQK_EXPORT void pqk_set_paper_invert(bool on, uint32_t paper, uint32_t ink, uint32_t src_paper);
// Os callbacks de acessibilidade do documento ativo (o parágrafo e o cursor).
PQK_EXPORT void pqk_set_accessibility(bool on);
// O autor dos comentários (D-088), para os documentos abertos depois.
PQK_EXPORT void pqk_set_author(const char* name);
// Os sons da máquina de escrever (D-095), tocados pelo PulseAudio numa
// thread própria ("pqk-som"). Ligar lê os sons gravados da pasta
// [samples_dir] (tecla-N.wav, espaco-N.wav, retorno.wav) e sintetiza o sino;
// desligar solta a memória deles e fecha a saída. O volume vai de 0 a 1.
// Sem PulseAudio (a biblioteca ou o servidor), o som fica mudo, em silêncio.
PQK_EXPORT void pqk_sound_set(bool enabled, double volume, const char* samples_dir);
// Toca um som: PQK_SOUND_KEY, _SPACE, _BACKSPACE, _RETURN ou _BELL. Volta
// logo; desligado, não faz nada.
PQK_EXPORT void pqk_sound_play(int32_t kind);
enum {
  PQK_SOUND_KEY = 0,
  PQK_SOUND_SPACE = 1,
  PQK_SOUND_BACKSPACE = 2,
  PQK_SOUND_RETURN = 3,
  PQK_SOUND_BELL = 4,
};
// Abre o documento em [path] oculto, para carregar o dicionário antes do
// primeiro capítulo (D-069). Só sem documento aberto; apaga o arquivo.
PQK_EXPORT void pqk_preload_spelling(const char* path);
// Define as variáveis de ambiente do LibreOffice. Chame no começo do main,
// antes de qualquer thread: o setenv com outra thread lendo o ambiente
// derruba o processo (D-072).
PQK_EXPORT void pqk_prepare_environment(void);
// Abre [src] oculto ("" para um documento novo), salva em [dst] no [format]
// ("odt", "fodt", "pdf", "epub", "docx") com as [options] do filtro ("" sem
// opções) e fecha, sem tocar nas abas. Responde PQK_EVENT_CONVERTED.
// [flags]: PQK_CONVERT_UPDATE_INDEXES atualiza os sumários e os índices antes
// de salvar (o compilar, D-086).
#define PQK_CONVERT_UPDATE_INDEXES 1
PQK_EXPORT void pqk_convert(int32_t id, const char* src, const char* dst, const char* format,
                            const char* options, int32_t flags);
// Como o pqk_convert, com um comando .uno: ([args]: o JSON dele) no documento
// oculto antes de salvar (a troca no livro, D-120). Sem a resposta do
// comando, nada é salvo e a resposta é um erro.
PQK_EXPORT void pqk_convert_with(int32_t id, const char* src, const char* dst, const char* format,
                                 const char* command, const char* args);
PQK_EXPORT void pqk_post_key(int32_t type, int32_t char_code, int32_t key_code);
PQK_EXPORT void pqk_post_mouse(int32_t type, int32_t x, int32_t y, int32_t count,
                               int32_t buttons, int32_t modifier);
PQK_EXPORT void pqk_uno(const char* command, const char* args_json);
PQK_EXPORT void pqk_save_as(const char* path, const char* format, const char* options);
PQK_EXPORT void pqk_command_values(const char* command);
// Arrasta a alça (ou o corpo) da imagem selecionada. type:
// LOK_SETGRAPHICSELECTION_START no ponto de partida, _END no de chegada.
PQK_EXPORT void pqk_set_graphic_selection(int32_t type, int32_t x, int32_t y);

// Entrada composta (IME). type: LOK_EXT_TEXTINPUT (pré-edição, ainda pode
// mudar) ou LOK_EXT_TEXTINPUT_END (confirma o texto).
PQK_EXPORT void pqk_ext_text_input(int32_t type, const char* text);
// A seleção como texto no mime pedido; responde com PQK_EVENT_TEXT_SELECTION.
PQK_EXPORT void pqk_text_selection(const char* mime);
// Cola dados (UTF-8) no cursor.
PQK_EXPORT void pqk_paste(const char* mime, const char* data);
// A área de transferência do sistema (D-099). Copiar: a seleção do ativo
// vai à área em text/html e em texto, e o plugin passa a ser o dono dela
// (o GtkClipboard) até outro programa copiar. Sem seleção, a área não muda.
PQK_EXPORT void pqk_clipboard_copy(void);
// Ler a área, depois de tudo o que já está na fila do kit (um colar logo
// depois de um copiar lê a cópia nova). Com [rich], o formato rico que o
// motor cola melhor (text/html, depois text/rtf); sem, só o texto. Cada
// chamada que devolve true recebe exatamente um PQK_EVENT_CLIPBOARD_READ
// ("vazio" sem a janela), a não ser que o kit desligue antes; false: o kit
// não está ligado, e não haverá resposta.
PQK_EXPORT bool pqk_clipboard_read(bool rich);
// Só os testes: põe na área [data] no [mime] (text/html, text/rtf ou
// text/plain...) com outro dono, como se outro programa tivesse copiado.
// Passa pela fila do kit, como o copiar.
PQK_EXPORT void pqk_debug_clipboard_offer(const char* mime, const char* data);
// Devolve ao sistema a memória dos caches do LibreOffice (ao ficar ocioso).
PQK_EXPORT void pqk_trim_memory(int32_t target);

// Título da janela do app (o Flutter no Linux não tem API para isso).
PQK_EXPORT void pqk_set_window_title(const char* title);

// Tela cheia de verdade (o modo zen, Fase 2B): gtk_window_fullscreen ou
// unfullscreen, na thread principal.
PQK_EXPORT void pqk_set_fullscreen(int32_t on);

// Plugins Lua: roda o código numa caixa de areia própria, na thread de
// plugins. psito.log vira PQK_EVENT_LUA_LOG; o fim, PQK_EVENT_LUA_DONE.
PQK_EXPORT void pqk_lua_run(const char* source, const char* chunk_name,
                            int64_t memory_limit, int64_t instruction_limit);

// Medidas (Fase 0).
PQK_EXPORT int64_t pqk_resident_bytes(void);
// Latência tecla → ladrilho pronto, em microssegundos: p50, p95, máximo.
// Devolve o número de amostras.
PQK_EXPORT int32_t pqk_key_latency(int64_t* p50_us, int64_t* p95_us, int64_t* max_us);
PQK_EXPORT void pqk_reset_key_latency(void);
// Luminância média (0–255) dos ladrilhos em uso: confere o papel escuro sem
// olhar a tela.
PQK_EXPORT double pqk_debug_tiles_luma(void);
// Para os testes (C1): uma linha por vaga pintada, "vaga,coluna,linha,escalaMilli,tinta",
// com a tinta contada contra [paper] (0xRRGGBB, pqk::countInk). Só lê, e não
// guarda nada. Liberar com pqk_free_string.
PQK_EXPORT char* pqk_debug_tiles(uint32_t paper, int32_t tolerance);

// As classes das fontes (1 mono, 2 com serifa, 4 sem serifa; 0 se não está
// instalada), uma família por linha na entrada e um número por linha na
// saída. Não passa pela thread do kit: é o fontconfig, não o LibreOffice.
// Liberar com pqk_free_string.
PQK_EXPORT char* pqk_font_classes(const char* families_by_line);

PQK_EXPORT void pqk_free_string(char* s);

#ifdef __cplusplus
}
#endif

#endif  // PSITO_QUILL_KIT_API_H_
