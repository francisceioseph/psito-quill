#include "plugin_confine.h"

#include <linux/audit.h>
#include <linux/filter.h>
#include <linux/seccomp.h>
#include <poll.h>
#include <sys/mman.h>
#include <sys/prctl.h>
#include <sys/resource.h>
#include <sys/syscall.h>
#include <unistd.h>

#include <cerrno>
#include <csignal>
#include <cstddef>

#if defined(__x86_64__)
#define PQK_AUDIT_ARCH AUDIT_ARCH_X86_64
#elif defined(__aarch64__)
#define PQK_AUDIT_ARCH AUDIT_ARCH_AARCH64
#else
#error "o filtro de chamadas dos plugins não conhece esta arquitetura"
#endif

// Compara o número da chamada; se for este, permite.
#define PQK_ALLOW(nr)                            \
  BPF_JUMP(BPF_JMP | BPF_JEQ | BPF_K, nr, 0, 1), \
      BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_ALLOW)

namespace pqk {

namespace {

// O espaço de endereços: o teto do Lua (16 MB) e as mensagens (1 MB) cabem
// com folga; as bibliotecas contam aqui sem ocupar memória de verdade.
constexpr rlim_t kAddressSpace = 128u << 20;

bool limit(__rlimit_resource what, rlim_t value) {
  const rlimit r{value, value};
  return setrlimit(what, &r) == 0;
}

bool filterSyscalls() {
  sock_filter filter[] = {
      BPF_STMT(BPF_LD | BPF_W | BPF_ABS, offsetof(seccomp_data, arch)),
      BPF_JUMP(BPF_JMP | BPF_JEQ | BPF_K, PQK_AUDIT_ARCH, 1, 0),
      BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_KILL_PROCESS),
      BPF_STMT(BPF_LD | BPF_W | BPF_ABS, offsetof(seccomp_data, nr)),
      // As mensagens. Só existem as entradas 0, 1 e 2: as outras fecharam.
      PQK_ALLOW(__NR_read),
      PQK_ALLOW(__NR_write),
      // A memória.
      PQK_ALLOW(__NR_brk),
      PQK_ALLOW(__NR_munmap),
      PQK_ALLOW(__NR_mremap),
      PQK_ALLOW(__NR_madvise),
      PQK_ALLOW(__NR_futex),
      PQK_ALLOW(__NR_clock_gettime),
      PQK_ALLOW(__NR_rt_sigreturn),
      PQK_ALLOW(__NR_exit),
      PQK_ALLOW(__NR_exit_group),
      // O mmap só sem execução: memória nova nunca vira código.
      BPF_JUMP(BPF_JMP | BPF_JEQ | BPF_K, __NR_mmap, 0, 3),
      BPF_STMT(BPF_LD | BPF_W | BPF_ABS, offsetof(seccomp_data, args[2])),
      BPF_JUMP(BPF_JMP | BPF_JSET | BPF_K, PROT_EXEC, 1, 0),
      BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_ALLOW),
      BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_ERRNO | EPERM),
  };
  const sock_fprog program{sizeof(filter) / sizeof(filter[0]), filter};
  return prctl(PR_SET_SECCOMP, SECCOMP_MODE_FILTER, &program) == 0;
}

}  // namespace

bool confinePlugin() {
  // O Quill fechou ou caiu: este processo morre junto.
  if (prctl(PR_SET_PDEATHSIG, SIGKILL) != 0) return false;
  // Se ele caiu antes desta linha, o sinal não vem; a entrada fechada diz.
  pollfd in{0, POLLIN, 0};
  if (poll(&in, 1, 0) < 0 || (in.revents & (POLLHUP | POLLERR | POLLNVAL))) return false;
  // Um arquivo que o Quill ou o LibreOffice deixou aberto não passa daqui.
  if (syscall(__NR_close_range, 3u, ~0u, 0u) != 0) return false;
  if (!limit(RLIMIT_CORE, 0) || !limit(RLIMIT_NPROC, 0) || !limit(RLIMIT_NOFILE, 3) ||
      !limit(RLIMIT_AS, kAddressSpace)) {
    return false;
  }
  if (prctl(PR_SET_NO_NEW_PRIVS, 1, 0, 0, 0) != 0) return false;
  return filterSyscalls();
}

}  // namespace pqk
