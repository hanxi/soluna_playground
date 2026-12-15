#include <lua.h>
#include <lauxlib.h>
#include <math.h>
#include <stdint.h>
#include <string.h>

#include "sokol/sokol_gfx.h"
#include "ring.glsl.h"
#include "materialapi.h"

struct ring_data {
	float outer;
	float inner;
	uint32_t color;
};

struct ring_instance {
	float ring[4];
	unsigned char color[4];
	float transform_index;
};

_Static_assert(sizeof(struct ring_data) == MATERIAL_DATA_SIZE, "ring payload size");

static int material_id;

static material_error
submit_ring(const struct material_item *item, void *out) {
	struct ring_data ring;
	memcpy(&ring, item->data, sizeof(ring));
	struct ring_instance *instance = out;
	instance->ring[0] = item->x;
	instance->ring[1] = item->y;
	instance->ring[2] = ring.outer;
	instance->ring[3] = ring.inner;
	instance->color[0] = (unsigned char)(ring.color >> 16);
	instance->color[1] = (unsigned char)(ring.color >> 8);
	instance->color[2] = (unsigned char)ring.color;
	instance->color[3] = (unsigned char)(ring.color >> 24);
	instance->transform_index = (float)item->transform_index;
	return NULL;
}

static void
pipeline_ring(sg_pipeline_desc *desc) {
	desc->layout.attrs[ATTR_ring_ring].format = SG_VERTEXFORMAT_FLOAT4;
	desc->layout.attrs[ATTR_ring_color].format = SG_VERTEXFORMAT_UBYTE4N;
	desc->layout.attrs[ATTR_ring_transform_index].format = SG_VERTEXFORMAT_FLOAT;
}

static const struct material_hook hooks[] = {
	{ "shader", { .shader = ring_shader_desc } },
	{ "pipeline", { .pipeline = pipeline_ring } },
	{ "submit", { .submit = submit_ring } },
	{ NULL, { NULL } },
};

static int
lset_material_id(lua_State *L) {
	material_id = luaL_checkinteger(L, 1);
	return 0;
}

static int
lring(lua_State *L) {
	if (material_id <= 0)
		return luaL_error(L, "Ring material is not registered");
	struct ring_data ring = {
		.outer = (float)luaL_checknumber(L, 1),
		.inner = (float)luaL_checknumber(L, 2),
		.color = (uint32_t)luaL_checkinteger(L, 3),
	};
	if (!isfinite(ring.outer) || !(ring.outer > 0.0f))
		return luaL_argerror(L, 1, "expected a positive radius");
	if (!(ring.inner >= 0.0f && ring.inner < ring.outer))
		return luaL_argerror(L, 2, "expected a radius smaller than the outer radius");
	if (!(ring.color & 0xff000000u))
		ring.color |= 0xff000000u;
	struct material_push_item item = { .sprite = -1, .data = &ring };
	return material_push(L, material_id, &item);
}

int
luaopen_playground_material_ring(lua_State *L) {
	luaL_checkversion(L);
	luaL_Reg functions[] = {
		{ "set_material_id", lset_material_id },
		{ "ring", lring },
		{ NULL, NULL },
	};
	luaL_newlib(L, functions);
	lua_pushinteger(L, sizeof(struct ring_instance));
	lua_setfield(L, -2, "instance_size");
	material_push_hooks(L, hooks);
	lua_setfield(L, -2, "hooks");
	return 1;
}
