#include "splash.h"

#include <cairo.h>

namespace {

constexpr int kWidth = 420;
constexpr int kHeight = 240;
constexpr int kIcon = 128;
// Arte neutra e escura: a família do tema é do Dart e ainda não carregou.
// Fora de lib/src/ui/tokens/ de propósito: é a casca nativa (D-108).
constexpr double kBackground[3] = {0.133, 0.137, 0.149};
constexpr double kText[3] = {0.93, 0.93, 0.92};

gboolean skip_splash(char** args) {
  // As medições (--bench) não desenham a mais, e os testes de integração não
  // querem uma janela a mais na tela.
  if (args != nullptr && args[0] != nullptr &&
      g_strcmp0(args[0], "--bench") == 0) {
    return TRUE;
  }
  return g_strcmp0(g_getenv("PSITO_QUILL_TESTE_SEM_FOCO"), "1") == 0;
}

// O ícone fica nos assets do Flutter, ao lado do executável.
cairo_surface_t* load_icon() {
  g_autofree gchar* exe = g_file_read_link("/proc/self/exe", nullptr);
  if (exe == nullptr) return nullptr;
  g_autofree gchar* dir = g_path_get_dirname(exe);
  g_autofree gchar* path = g_build_filename(
      dir, "data", "flutter_assets", "assets", "icon",
      "org.psito.quill-128.png", nullptr);
  cairo_surface_t* s = cairo_image_surface_create_from_png(path);
  if (cairo_surface_status(s) != CAIRO_STATUS_SUCCESS) {
    cairo_surface_destroy(s);
    return nullptr;
  }
  return s;
}

gboolean on_draw(GtkWidget*, cairo_t* cr, gpointer data) {
  auto* icon = static_cast<cairo_surface_t*>(data);
  cairo_set_source_rgb(cr, kBackground[0], kBackground[1], kBackground[2]);
  cairo_paint(cr);
  cairo_set_source_surface(cr, icon, (kWidth - kIcon) / 2.0, 28);
  cairo_paint(cr);
  cairo_set_source_rgb(cr, kText[0], kText[1], kText[2]);
  cairo_select_font_face(cr, "sans-serif", CAIRO_FONT_SLANT_NORMAL,
                         CAIRO_FONT_WEIGHT_NORMAL);
  cairo_set_font_size(cr, 26);
  cairo_text_extents_t e;
  cairo_text_extents(cr, "Psito Quill", &e);
  cairo_move_to(cr, (kWidth - e.width) / 2.0 - e.x_bearing, 196);
  cairo_show_text(cr, "Psito Quill");
  return TRUE;
}

void on_destroy(GtkWidget*, gpointer data) {
  cairo_surface_destroy(static_cast<cairo_surface_t*>(data));
}

}  // namespace

GtkWidget* splash_show(char** dart_arguments) {
  if (skip_splash(dart_arguments)) return nullptr;
  cairo_surface_t* icon = load_icon();
  if (icon == nullptr) return nullptr;

  GtkWidget* window = gtk_window_new(GTK_WINDOW_TOPLEVEL);
  GtkWindow* w = GTK_WINDOW(window);
  gtk_window_set_decorated(w, FALSE);
  gtk_window_set_type_hint(w, GDK_WINDOW_TYPE_HINT_SPLASHSCREEN);
  gtk_window_set_skip_taskbar_hint(w, TRUE);
  gtk_window_set_skip_pager_hint(w, TRUE);
  gtk_window_set_resizable(w, FALSE);
  // Não toma o foco: quem está digitando em outra janela continua nela.
  gtk_window_set_accept_focus(w, FALSE);
  gtk_window_set_focus_on_map(w, FALSE);
  gtk_window_set_position(w, GTK_WIN_POS_CENTER);
  gtk_window_set_default_size(w, kWidth, kHeight);
  gtk_window_set_title(w, "Psito Quill");

  GtkWidget* area = gtk_drawing_area_new();
  gtk_widget_set_size_request(area, kWidth, kHeight);
  g_signal_connect(area, "draw", G_CALLBACK(on_draw), icon);
  g_signal_connect(window, "destroy", G_CALLBACK(on_destroy), icon);
  gtk_container_add(GTK_CONTAINER(window), area);
  gtk_widget_show_all(window);
  return window;
}

void splash_close(GtkWidget* splash) {
  if (splash != nullptr) gtk_widget_destroy(splash);
}
