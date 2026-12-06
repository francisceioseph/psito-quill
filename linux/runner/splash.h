#ifndef RUNNER_SPLASH_H_
#define RUNNER_SPLASH_H_

#include <gtk/gtk.h>

// A janelinha de inicialização (D-108): aparece antes de o Flutter ter o
// primeiro quadro e some quando a janela principal aparece. Devolve nullptr
// (sem janelinha) nas medições e nos testes, ou se a arte não for achada.
GtkWidget* splash_show(char** dart_arguments);

// Fecha a janelinha e solta a arte. Aceita nullptr.
void splash_close(GtkWidget* splash);

#endif  // RUNNER_SPLASH_H_
