#include "lua_json.h"

#include <lua.hpp>

#include <cmath>
#include <cstdio>

#include "json_scan.h"
#include "plugin_wire.h"

namespace pqk {

namespace {

constexpr int kMaxDepth = 16;

struct Writer {
  lua_State* L;
  std::string& out;
  size_t limit;

  void check() const {
    if (out.size() > limit) luaL_error(L, "o valor é grande demais");
  }

  void text(int index) {
    size_t n;
    const char* s = lua_tolstring(L, index, &n);
    if (n > limit) luaL_error(L, "o valor é grande demais");
    appendJsonString(out, s, n);
    check();
  }

  void value(int index, int depth) {
    if (depth > kMaxDepth) luaL_error(L, "tabelas demais, uma dentro da outra");
    luaL_checkstack(L, 4, nullptr);
    index = lua_absindex(L, index);
    char number[40];
    switch (lua_type(L, index)) {
      case LUA_TNIL: out += "null"; break;
      case LUA_TBOOLEAN: out += lua_toboolean(L, index) ? "true" : "false"; break;
      case LUA_TSTRING: text(index); break;
      case LUA_TNUMBER:
        if (lua_isinteger(L, index)) {
          snprintf(number, sizeof number, "%lld", static_cast<long long>(lua_tointeger(L, index)));
        } else {
          const double d = lua_tonumber(L, index);
          if (!std::isfinite(d)) luaL_error(L, "um número infinito ou inválido não vai ao Quill");
          snprintf(number, sizeof number, "%.17g", d);
        }
        out += number;
        break;
      case LUA_TTABLE: table(index, depth); break;
      default: luaL_error(L, "um valor do tipo %s não vai ao Quill", luaL_typename(L, index));
    }
    check();
  }

  void table(int index, int depth) {
    const lua_Unsigned n = lua_rawlen(L, index);
    if (n > 0) {
      out += '[';
      for (lua_Unsigned i = 1; i <= n; ++i) {
        if (i > 1) out += ',';
        if (lua_rawgeti(L, index, static_cast<lua_Integer>(i)) == LUA_TNIL) {
          luaL_error(L, "uma lista com buracos não vai ao Quill");
        }
        value(-1, depth + 1);
        lua_pop(L, 1);
      }
      out += ']';
      // Uma lista com campos de nome perderia os campos em silêncio.
      lua_Unsigned keys = 0;
      for (lua_pushnil(L); lua_next(L, index); lua_pop(L, 1)) ++keys;
      if (keys != n) luaL_error(L, "a tabela mistura uma lista e campos com nome");
      return;
    }
    out += '{';
    bool first = true;
    for (lua_pushnil(L); lua_next(L, index); lua_pop(L, 1)) {
      if (lua_type(L, -2) != LUA_TSTRING) {
        luaL_error(L, "os campos de uma tabela precisam ter nomes de texto");
      }
      if (!first) out += ',';
      first = false;
      text(-2);
      out += ':';
      value(-1, depth + 1);
    }
    out += '}';
  }
};

struct Reader {
  lua_State* L;
  JsonScan& scan;
  std::string& scratch;
  const std::string& json;

  bool value(int depth) {
    if (depth > kMaxDepth) return false;
    luaL_checkstack(L, 4, nullptr);
    switch (scan.peek()) {
      case '"':
        if (!text()) return false;
        lua_pushlstring(L, scratch.data(), scratch.size());
        return true;
      case '{': return object(depth);
      case '[': return list(depth);
      case 't': lua_pushboolean(L, 1); return scan.word("true");
      case 'f': lua_pushboolean(L, 0); return scan.word("false");
      case 'n': lua_pushnil(L); return scan.word("null");
      default: return number();
    }
  }

  bool text() {
    scratch.clear();
    return scan.string(scratch);
  }

  bool number() {
    size_t begin = 0, end = 0;
    if (!scan.number(begin, end) || end - begin > 40) return false;
    char digits[48];
    json.copy(digits, end - begin, begin);
    digits[end - begin] = '\0';
    // O Lua decide se é inteiro, como num programa dele.
    return lua_stringtonumber(L, digits) != 0;
  }

  bool object(int depth) {
    scan.eat('{');
    lua_newtable(L);
    if (scan.eat('}')) return true;
    do {
      if (!text()) return false;
      lua_pushlstring(L, scratch.data(), scratch.size());
      if (!scan.eat(':') || !value(depth + 1)) return false;
      lua_rawset(L, -3);
    } while (scan.eat(','));
    return scan.eat('}');
  }

  bool list(int depth) {
    scan.eat('[');
    lua_newtable(L);
    if (scan.eat(']')) return true;
    lua_Integer i = 0;
    do {
      if (!value(depth + 1)) return false;
      lua_rawseti(L, -2, ++i);
    } while (scan.eat(','));
    return scan.eat(']');
  }
};

}  // namespace

void appendJson(lua_State* L, int index, std::string& out, size_t limit) {
  Writer{L, out, limit}.value(index, 0);
}

bool pushJson(lua_State* L, const std::string& json, std::string& scratch) {
  const int top = lua_gettop(L);
  JsonScan scan(json);
  if (Reader{L, scan, scratch, json}.value(0) && scan.atEnd()) return true;
  lua_settop(L, top);
  return false;
}

}  // namespace pqk
