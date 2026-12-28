#include "lua_sandbox.h"

#include <lua.hpp>

#include <cstdlib>

#include "lua_json.h"
#include "plugin_api.h"

namespace pqk {

namespace {

constexpr int kHookEvery = 1000;  // o hook roda a cada 1000 instruções
const char* const kSelfKey = "pqk.sandbox";
const char* const kCommandKey = "pqk.comando";
constexpr size_t kMaxArgs = 1000 * 1000;  // cabe numa mensagem de 1 MB

LuaSandbox* self(lua_State* L) {
  lua_getfield(L, LUA_REGISTRYINDEX, kSelfKey);
  auto* s = static_cast<LuaSandbox*>(lua_touserdata(L, -1));
  lua_pop(L, 1);
  return s;
}

}  // namespace

LuaSandbox::LuaSandbox(size_t memoryLimit, uint64_t instructionLimit, LogFn log, AskFn ask)
    : limit_(memoryLimit), instructionLimit_(instructionLimit), log_(std::move(log)), ask_(std::move(ask)) {
  L_ = lua_newstate(&LuaSandbox::alloc, this);
  if (!L_) return;
  lua_pushlightuserdata(L_, this);
  lua_setfield(L_, LUA_REGISTRYINDEX, kSelfKey);
  openSafeLibs();
  openApi();
}

LuaSandbox::~LuaSandbox() {
  if (L_) lua_close(L_);
}

// Alocador com teto. Devolver NULL faz o Lua lançar "not enough memory".
void* LuaSandbox::alloc(void* ud, void* ptr, size_t osize, size_t nsize) {
  auto* s = static_cast<LuaSandbox*>(ud);
  // Quando ptr é NULL, osize é o tipo do objeto, não um tamanho.
  const size_t old = ptr ? osize : 0;
  if (nsize == 0) {
    s->used_ -= old;
    free(ptr);
    return nullptr;
  }
  if (nsize > old && s->used_ + (nsize - old) > s->limit_) return nullptr;
  void* p = realloc(ptr, nsize);
  if (p) s->used_ = s->used_ - old + nsize;
  return p;
}

void LuaSandbox::countHook(lua_State* L, lua_Debug*) {
  LuaSandbox* s = self(L);
  // Uma corrotina guarda o hook dela: a de uma chamada interrompida ainda
  // conta de uma em uma na chamada seguinte.
  s->instructions_ += static_cast<uint64_t>(lua_gethookcount(L));
  if (s->instructions_ > s->instructionLimit_) {
    // Depois do limite, o hook passa a rodar a cada instrução. Assim um
    // pcall que engole o erro não ganha mais 1000 instruções: a primeira
    // instrução fora dele já falha de novo, até o erro sair do plugin.
    lua_sethook(L, &LuaSandbox::countHook, LUA_MASKCOUNT, 1);
    luaL_error(L, "plugin interrompido: passou de %I instruções",
               static_cast<lua_Integer>(s->instructionLimit_));
  }
}

int LuaSandbox::luaLog(lua_State* L) {
  LuaSandbox* s = self(L);
  int n = lua_gettop(L);
  luaL_Buffer b;
  luaL_buffinit(L, &b);
  for (int i = 1; i <= n; ++i) {
    if (i > 1) luaL_addchar(&b, '\t');
    luaL_tolstring(L, i, nullptr);
    luaL_addvalue(&b);
  }
  luaL_pushresult(&b);
  if (s->log_) s->log_(lua_tostring(L, -1));
  return 0;
}

// Um __gc roda na coleta, onde o Lua desliga o hook: um laço ali não pararia.
// O Lua só olha o campo ao ligar a metatabela, então recusar aqui basta.
int LuaSandbox::luaSetMetatable(lua_State* L) {
  luaL_checktype(L, 1, LUA_TTABLE);
  luaL_argexpected(L, lua_isnil(L, 2) || lua_istable(L, 2), 2, "nil or table");
  if (lua_istable(L, 2)) {
    lua_pushliteral(L, "__gc");
    if (lua_rawget(L, 2) != LUA_TNIL) return luaL_error(L, "__gc não é permitido num plugin");
    lua_pop(L, 1);
  }
  if (luaL_getmetafield(L, 1, "__metatable") != LUA_TNIL) {
    return luaL_error(L, "cannot change a protected metatable");
  }
  lua_settop(L, 2);
  lua_setmetatable(L, 1);
  return 1;
}

// load(chunk, name) só de texto: o modo "t" recusa bytecode, que pode quebrar
// a VM. O ambiente é sempre o global da sandbox.
int LuaSandbox::luaLoadText(lua_State* L) {
  size_t len;
  const char* src = luaL_checklstring(L, 1, &len);
  const char* name = luaL_optstring(L, 2, "=(load)");
  if (luaL_loadbufferx(L, src, len, name, "t") != LUA_OK) {
    lua_pushnil(L);
    lua_insert(L, -2);
    return 2;
  }
  return 1;
}

void LuaSandbox::openSafeLibs() {
  static const luaL_Reg libs[] = {
      {LUA_GNAME, luaopen_base},          {LUA_STRLIBNAME, luaopen_string},
      {LUA_TABLIBNAME, luaopen_table},    {LUA_MATHLIBNAME, luaopen_math},
      {LUA_UTF8LIBNAME, luaopen_utf8},    {LUA_COLIBNAME, luaopen_coroutine},
      {nullptr, nullptr}};
  for (const luaL_Reg* lib = libs; lib->func; ++lib) {
    luaL_requiref(L_, lib->name, lib->func, 1);
    lua_pop(L_, 1);
  }
  // Tira da base o que lê arquivos ou carrega bytecode.
  for (const char* name : {"dofile", "loadfile", "load", "collectgarbage"}) {
    lua_pushnil(L_);
    lua_setglobal(L_, name);
  }
  lua_pushcfunction(L_, &LuaSandbox::luaLoadText);
  lua_setglobal(L_, "load");
  lua_pushcfunction(L_, &LuaSandbox::luaSetMetatable);
  lua_setglobal(L_, "setmetatable");
  // O print escreveria na saída do processo, que é das mensagens (D-121).
  lua_pushcfunction(L_, &LuaSandbox::luaLog);
  lua_setglobal(L_, "print");
  // string.dump gera bytecode: fora.
  lua_getglobal(L_, LUA_STRLIBNAME);
  lua_pushnil(L_);
  lua_setfield(L_, -2, "dump");
  lua_pop(L_, 1);

}

void LuaSandbox::openApi() {
  if (luaL_loadbufferx(L_, kPluginApi, sizeof kPluginApi - 1, "=psito", "t") != LUA_OK) abort();
  lua_pushcfunction(L_, &LuaSandbox::luaAsk);
  lua_call(L_, 1, 2);
  lua_setfield(L_, LUA_REGISTRYINDEX, kCommandKey);
  lua_pushcfunction(L_, &LuaSandbox::luaLog);
  lua_setfield(L_, -2, "log");
  lua_setglobal(L_, "psito");
}

int LuaSandbox::luaAsk(lua_State* L) {
  LuaSandbox* s = self(L);
  if (!s->ask_) return luaL_error(L, "o Quill não está ouvindo");
  s->name_ = luaL_checkstring(L, 1);
  s->args_.clear();
  appendJson(L, 2, s->args_, kMaxArgs);
  s->reply_ = s->ask_(s->name_, s->args_);
  if (!pushJson(L, s->reply_, s->scratch_) || !lua_istable(L, -1)) {
    return luaL_error(L, "o Quill respondeu algo que não se lê");
  }
  // Uma resposta de 1 MB não fica guardada até o próximo pedido.
  std::string().swap(s->reply_);
  return 1;
}

LuaResult LuaSandbox::run(const std::string& source, const std::string& chunkName) {
  if (!L_) return finish(LUA_ERRMEM);
  int status = luaL_loadbufferx(L_, source.data(), source.size(), ("=" + chunkName).c_str(), "t");
  if (status == LUA_OK) {
    instructions_ = 0;
    lua_sethook(L_, &LuaSandbox::countHook, LUA_MASKCOUNT, kHookEvery);
    status = lua_pcall(L_, 0, 0, 0);
  }
  return finish(status);
}

LuaResult LuaSandbox::command(const std::string& id) {
  if (!L_) return finish(LUA_ERRMEM);
  instructions_ = 0;
  lua_sethook(L_, &LuaSandbox::countHook, LUA_MASKCOUNT, kHookEvery);
  lua_getfield(L_, LUA_REGISTRYINDEX, kCommandKey);
  lua_pushlstring(L_, id.data(), id.size());
  return finish(lua_pcall(L_, 1, 0, 0));
}

LuaResult LuaSandbox::finish(int status) {
  LuaResult r;
  if (!L_) {
    r.error = "sem memória para criar o estado Lua";
    return r;
  }
  if (status == LUA_OK) {
    r.ok = true;
  } else {
    r.error = status == LUA_ERRMEM ? "plugin passou do teto de memória"
                                   : (lua_tostring(L_, -1) ? lua_tostring(L_, -1) : "erro");
    lua_pop(L_, 1);
  }
  // Devolve ao teto o que o código largou.
  lua_gc(L_, LUA_GCCOLLECT);
  return r;
}

}  // namespace pqk
