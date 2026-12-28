// A caixa de areia de um plugin Lua 5.4.
//
// - Um lua_State por plugin, com um alocador que tem teto de bytes.
// - Só as bibliotecas seguras: base (sem dofile, loadfile e load de bytecode),
//   string, table, math, utf8 e coroutine. Sem io, os, package, debug, e sem
//   o __gc nas metatabelas.
// - Um hook de contagem que interrompe o código depois de N instruções, para
//   um laço infinito parar com um erro. Uma função em C que demora (um padrão
//   de texto) não passa por ele: quem a para é o Quill, que mata o processo
//   do plugin (D-121).
// - A API psito.* é o plugin_api.h: o psito.log fica aqui, e o resto vira um
//   pedido ao Quill, pela AskFn.
//
// Não é thread-safe: cada sandbox vive numa thread só.
#pragma once

#include <cstdint>
#include <functional>
#include <string>

struct lua_State;
struct lua_Debug;

namespace pqk {

struct LuaResult {
  bool ok = false;
  std::string error;  // vazio se ok
};

class LuaSandbox {
 public:
  using LogFn = std::function<void(const std::string&)>;

  // Manda um pedido ao Quill e espera: a função e os argumentos em JSON. O que
  // volta é um objeto JSON com `valor` ou `erro`.
  using AskFn = std::function<std::string(const std::string& name, const std::string& args)>;

  // memoryLimit em bytes; instructionLimit por chamada de run() e
  // de command().
  LuaSandbox(size_t memoryLimit, uint64_t instructionLimit, LogFn log, AskFn ask = nullptr);
  ~LuaSandbox();

  LuaSandbox(const LuaSandbox&) = delete;
  LuaSandbox& operator=(const LuaSandbox&) = delete;

  // Roda o código-fonte (só texto, nunca bytecode).
  LuaResult run(const std::string& source, const std::string& chunkName);

  // Roda a função que o plugin ligou a este comando (psito.comando).
  LuaResult command(const std::string& id);

  size_t memoryUsed() const { return used_; }
  size_t memoryLimit() const { return limit_; }
  bool valid() const { return L_ != nullptr; }

 private:
  static void* alloc(void* ud, void* ptr, size_t osize, size_t nsize);
  static void countHook(lua_State* L, ::lua_Debug* ar);
  static int luaLog(lua_State* L);
  static int luaAsk(lua_State* L);
  static int luaLoadText(lua_State* L);
  static int luaSetMetatable(lua_State* L);
  void openSafeLibs();
  void openApi();
  LuaResult finish(int status);

  lua_State* L_ = nullptr;
  size_t limit_;
  size_t used_ = 0;
  uint64_t instructionLimit_;
  uint64_t instructions_ = 0;
  LogFn log_;
  AskFn ask_;
  // Os textos de um pedido: membros, porque um erro do Lua pula destrutores.
  std::string name_, args_, reply_, scratch_;
};

}  // namespace pqk
