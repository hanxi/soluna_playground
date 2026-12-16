#include <lua.h>
#include <lauxlib.h>

LUA_API void luaapi_init(lua_State *L);
void materialapi_init(lua_State *L);
int luaopen_playground_material_rounded_rect(lua_State *L);
int luaopen_playground_material_ring(lua_State *L);
int luaopen_playground_material_svg_resolve(lua_State *L);
int luaopen_playground_material_gradient(lua_State *L);
int luaopen_vg(lua_State *L);
int luaopen_svg(lua_State *L);

#if defined(_WIN32)
#define PLAYGROUND_EXPORT __declspec(dllexport)
#else
#define PLAYGROUND_EXPORT __attribute__((visibility("default")))
#endif

PLAYGROUND_EXPORT int
playground_init(lua_State *L) {
	luaapi_init(L);
	materialapi_init(L);
	luaL_Reg libs[] = {
		{ "playground.material.rounded_rect", luaopen_playground_material_rounded_rect },
		{ "playground.material.ring", luaopen_playground_material_ring },
		{ "playground.material.svg_resolve", luaopen_playground_material_svg_resolve },
		{ "playground.material.gradient", luaopen_playground_material_gradient },
		// soluna-vg / soluna-svg are compiled into this library
		{ "ext.vg", luaopen_vg },
		{ "ext.svg", luaopen_svg },
		{ NULL, NULL },
	};
	luaL_newlib(L, libs);
	return 1;
}
