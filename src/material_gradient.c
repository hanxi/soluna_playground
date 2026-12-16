#include <lua.h>
#include <lauxlib.h>
#include <math.h>
#include <stdint.h>
#include <string.h>

#include "sokol/sokol_gfx.h"
#include "gradient.glsl.h"
#include "materialapi.h"

// Two affine rows, evaluated in a unit square centered on the mask. Reserve
// one low bit in each coefficient of the first row for the three mode bits.
struct gradient_data {
	int16_t row[6];
};
_Static_assert(sizeof(struct gradient_data) == MATERIAL_DATA_SIZE, "gradient payload size");

struct gradient_instance {
	float placement[4];  // center, transform index, mask size
	float u[4];          // affine row, radial
	float v[4];          // affine row, spread
};

static int material_id;

static material_error
submit_gradient(const struct material_item *item, void *out) {
	struct gradient_data data;
	memcpy(&data, item->data, sizeof(data));
	struct gradient_instance *inst = out;
	inst->placement[0] = item->x;
	inst->placement[1] = item->y;
	inst->placement[2] = (float)item->transform_index;
	inst->placement[3] = item->rect.w;
	int mode = 0;
	for (int i = 0; i < 3; ++i) {
		mode |= (data.row[i] & 1) << i;
		inst->u[i] = (data.row[i] & ~1) / 2048.0f;
		inst->v[i] = data.row[i + 3] / 2048.0f;
	}
	inst->u[3] = (float)(mode & 1);
	inst->v[3] = (float)(mode >> 1);
	return NULL;
}

static void
pipeline_gradient(sg_pipeline_desc *desc) {
	desc->layout.attrs[ATTR_gradient_placement].format = SG_VERTEXFORMAT_FLOAT4;
	desc->layout.attrs[ATTR_gradient_row_u].format = SG_VERTEXFORMAT_FLOAT4;
	desc->layout.attrs[ATTR_gradient_row_v].format = SG_VERTEXFORMAT_FLOAT4;
}

static const struct material_hook hooks[] = {
	{ "shader", { .shader = gradient_shader_desc } },
	{ "pipeline", { .pipeline = pipeline_gradient } },
	{ "submit", { .submit = submit_gradient } },
	{ NULL, { NULL } },
};

static int
lset_material_id(lua_State *L) {
	material_id = luaL_checkinteger(L, 1);
	return 0;
}

static int
ldraw(lua_State *L) {
	lua_Integer sprite = luaL_checkinteger(L, 1);
	luaL_argcheck(L, sprite > 0 && sprite <= INT32_MAX, 1, "invalid mask sprite");
	static const char *const spreads[] = { "pad", "repeat", "reflect", NULL };
	int mode = lua_toboolean(L, 2) | (luaL_checkoption(L, 3, "pad", spreads) << 1);
	struct gradient_data data;
	for (int i = 0; i < 6; ++i) {
		double v = luaL_checknumber(L, i + 4);
		double fixed = i < 3 ? 2 * round(v * 1024) : round(v * 2048);
		if (!(fixed >= INT16_MIN && fixed <= INT16_MAX))
			return luaL_error(L, "Gradient transform outside mask range");
		data.row[i] = (int16_t)fixed;
		if (i < 3)
			data.row[i] |= (mode >> i) & 1;
	}
	struct material_push_item item = { .sprite = (int)sprite - 1, .data = &data };
	return material_push(L, material_id, &item);
}

int
luaopen_playground_material_gradient(lua_State *L) {
	luaL_checkversion(L);
	luaL_Reg functions[] = {
		{ "set_material_id", lset_material_id },
		{ "draw", ldraw },
		{ NULL, NULL },
	};
	luaL_newlib(L, functions);
	lua_pushinteger(L, sizeof(struct gradient_instance));
	lua_setfield(L, -2, "instance_size");
	material_push_hooks(L, hooks);
	lua_setfield(L, -2, "hooks");
	return 1;
}
