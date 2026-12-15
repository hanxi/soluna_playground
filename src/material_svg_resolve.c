#include <lua.h>
#include <lauxlib.h>
#include <stdint.h>
#include <string.h>

#include "sokol/sokol_gfx.h"
#include "svg_resolve.glsl.h"
#include "materialapi.h"

struct resolve_instance {
	float placement[3];	// destination x, y and source pixels per logical pixel
	float source_rect[4];
};

static int material_id;

static material_error
submit_resolve(const struct material_item *item, void *out) {
	struct resolve_instance *instance = out;
	uint16_t rect[5];
	memcpy(rect, item->data, sizeof(rect));
	if (rect[0] + rect[2] > item->rect.w || rect[1] + rect[3] > item->rect.h)
		return "SVG resolve rectangle is outside its render target";
	instance->placement[0] = item->x;
	instance->placement[1] = item->y;
	instance->placement[2] = rect[4];
	for (int i = 0; i < 4; ++i)
		instance->source_rect[i] = rect[i];
	return NULL;
}

static void
pipeline_resolve(sg_pipeline_desc *desc) {
	desc->layout.attrs[ATTR_svg_resolve_placement].format = SG_VERTEXFORMAT_FLOAT3;
	desc->layout.attrs[ATTR_svg_resolve_source_rect].format = SG_VERTEXFORMAT_FLOAT4;
}

static const struct material_hook hooks[] = {
	{ "shader", { .shader = svg_resolve_shader_desc } },
	{ "pipeline", { .pipeline = pipeline_resolve } },
	{ "submit", { .submit = submit_resolve } },
	{ NULL, { NULL } },
};

static int
lset_material_id(lua_State *L) {
	material_id = luaL_checkinteger(L, 1);
	return 0;
}

static int
lresolve(lua_State *L) {
	if (material_id <= 0)
		return luaL_error(L, "SVG resolve material is not registered");
	lua_Integer sprite = luaL_checkinteger(L, 1);
	if (sprite <= 0 || sprite > INT32_MAX)
		return luaL_argerror(L, 1, "expected a valid render target sprite");
	// material_push copies MATERIAL_DATA_SIZE bytes from the payload.
	uint16_t rect[MATERIAL_DATA_SIZE / sizeof(uint16_t)] = {0};
	for (int i = 0; i < 5; ++i) {
		lua_Integer value = luaL_checkinteger(L, i + 2);
		if (value < (i >= 2) || value > UINT16_MAX)
			return luaL_argerror(L, i + 2, "invalid source rectangle");
		rect[i] = (uint16_t)value;
	}
	struct material_push_item item = { .sprite = (int)sprite - 1, .data = rect };
	return material_push(L, material_id, &item);
}

int
luaopen_playground_material_svg_resolve(lua_State *L) {
	luaL_checkversion(L);
	luaL_Reg functions[] = {
		{ "set_material_id", lset_material_id },
		{ "resolve", lresolve },
		{ NULL, NULL },
	};
	luaL_newlib(L, functions);
	lua_pushinteger(L, sizeof(struct resolve_instance));
	lua_setfield(L, -2, "instance_size");
	material_push_hooks(L, hooks);
	lua_setfield(L, -2, "hooks");
	return 1;
}
