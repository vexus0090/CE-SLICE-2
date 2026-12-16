/*
** CE-SLICE: funciones de Lua 5.2/LuaJIT que linc_luajit espera y Lua 5.1.1 no trae.
*/
#include <stdio.h>
#include "lua.h"
#include "lauxlib.h"

LUALIB_API void luaL_traceback (lua_State *L, lua_State *L1, const char *msg, int level) {
  lua_Debug ar;
  int top0 = lua_gettop(L);
  int shown = 0;
  if (msg) lua_pushfstring(L, "%s\n", msg);
  lua_pushstring(L, "stack traceback:");
  while (lua_getstack(L1, level++, &ar) && shown < 24) {
    lua_getinfo(L1, "Sln", &ar);
    lua_pushfstring(L, "\n\t%s:%d: in function '%s'", ar.short_src, ar.currentline,
                    ar.name ? ar.name : "?");
    shown++;
  }
  lua_concat(L, lua_gettop(L) - top0);
}
