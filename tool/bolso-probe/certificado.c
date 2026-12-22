// Sonda B0 do Quill de bolso: o certificado do computador pelo GnuTLS que o
// GTK já traz (pelo CUPS), sem cabeçalhos nem ferramenta de fora.
// cc certificado.c -o certificado -l:libgnutls.so.30
// Uso: certificado <saida-sem-extensão>   (grava .crt e .key, em PEM)
#include <stdio.h>
#include <stdlib.h>
#include <sys/stat.h>
#include <time.h>
typedef struct { unsigned char* data; unsigned int size; } datum;
int gnutls_x509_privkey_init(void**);
int gnutls_x509_privkey_generate(void*, int algo, unsigned bits, unsigned flags);
int gnutls_x509_privkey_export2_pkcs8(void*, int fmt, const char* pass, unsigned flags, datum*);
int gnutls_x509_crt_init(void**);
int gnutls_x509_crt_set_version(void*, unsigned);
int gnutls_x509_crt_set_serial(void*, const void*, size_t);
int gnutls_x509_crt_set_activation_time(void*, time_t);
int gnutls_x509_crt_set_expiration_time(void*, time_t);
int gnutls_x509_crt_set_dn(void*, const char*, const char**);
int gnutls_x509_crt_set_key(void*, void*);
int gnutls_x509_crt_sign2(void*, void*, void*, int dig, unsigned flags);
int gnutls_x509_crt_export2(void*, int fmt, datum*);
int gnutls_rnd(int level, void*, size_t);
#define OK(x) do { int r = (x); if (r < 0) { fprintf(stderr, "%s: %d\n", #x, r); return 1; } } while (0)
static int grava(const char* base, const char* ext, datum d) {
  char p[4096];
  snprintf(p, sizeof p, "%s%s", base, ext);
  FILE* f = fopen(p, "wb");
  if (!f) return 1;
  fwrite(d.data, 1, d.size, f);
  return fclose(f);
}
int main(int c, char** v) {
  if (c < 2) return 2;
  umask(077);
  void *k, *t;
  unsigned char serie[16];
  datum pk, pc;
  OK(gnutls_rnd(1, serie, sizeof serie));
  serie[0] = (serie[0] & 0x7f) | 1;
  OK(gnutls_x509_privkey_init(&k));
  OK(gnutls_x509_privkey_generate(k, 4 /* ECDSA */, 256, 0));
  OK(gnutls_x509_crt_init(&t));
  OK(gnutls_x509_crt_set_version(t, 3));
  OK(gnutls_x509_crt_set_serial(t, serie, sizeof serie));
  OK(gnutls_x509_crt_set_activation_time(t, time(0) - 86400));
  OK(gnutls_x509_crt_set_expiration_time(t, time(0) + 20L * 365 * 86400));
  OK(gnutls_x509_crt_set_dn(t, "CN=quill", 0));  // sem nome de máquina nem de pessoa
  OK(gnutls_x509_crt_set_key(t, k));
  OK(gnutls_x509_crt_sign2(t, t, k, 6 /* SHA-256 */, 0));
  OK(gnutls_x509_crt_export2(t, 1, &pc));
  OK(gnutls_x509_privkey_export2_pkcs8(k, 1, 0, 1 /* sem senha */, &pk));
  return grava(v[1], ".crt", pc) || grava(v[1], ".key", pk);
}
