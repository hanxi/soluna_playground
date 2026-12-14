#include <lua.h>
#include <lauxlib.h>
#include <stddef.h>
#include <stdint.h>

#include "sokol/sokol_gfx.h"
#include "rounded_rect.glsl.h"
#include "materialapi.h"

struct color {
	unsigned char channel[4];
};

// One 12 byte payload per rounded rect, the size of MATERIAL_DATA_SIZE.
struct rounded_payload {
	uint32_t size;		// width << 16 | height
	uint32_t shape;		// radius << 16 | border_width
	uint32_t fill;		// ARGB
};

typedef char rounded_payload_size_check[sizeof(struct rounded_payload) == MATERIAL_DATA_SIZE ? 1 : -1];

struct rounded_inst {
	float rect[4];
	float shape[4];
	struct color fill_color;
	struct color border_color;
};

static int material_id = 0;

static struct color
color_from_u32(uint32_t color) {
	struct color c;
	if (!(color & 0xff000000u)) {
		color |= 0xff000000u;
	}
	c.channel[0] = (unsigned char)((color >> 16) & 0xff);
	c.channel[1] = (unsigned char)((color >> 8) & 0xff);
	c.channel[2] = (unsigned char)(color & 0xff);
	c.channel[3] = (unsigned char)((color >> 24) & 0xff);
	return c;
}

static material_error
submit_rounded_rect(const struct material_item *item, void *out) {
	const struct rounded_payload *payload = (const struct rounded_payload *)item->data;
	struct rounded_inst *inst = (struct rounded_inst *)out;
	inst->rect[0] = item->x;
	inst->rect[1] = item->y;
	inst->rect[2] = (float)(payload->size >> 16);
	inst->rect[3] = (float)(payload->size & 0xffff);
	inst->shape[0] = (float)(payload->shape >> 16);
	inst->shape[1] = (float)(payload->shape & 0xffff);
	inst->shape[2] = 0.0f;
	inst->shape[3] = 0.0f;
	inst->fill_color = color_from_u32(payload->fill);
	// the payload has no room for a second color, so the border is drawn
	// with the fill color (the shader then mixes a color with itself)
	inst->border_color = inst->fill_color;
	return NULL;
}

static void
pipeline_rounded_rect(sg_pipeline_desc *desc) {
	desc->layout.attrs[ATTR_rounded_rect_rect].format = SG_VERTEXFORMAT_FLOAT4;
	desc->layout.attrs[ATTR_rounded_rect_shape].format = SG_VERTEXFORMAT_FLOAT4;
	desc->layout.attrs[ATTR_rounded_rect_fill_color].format = SG_VERTEXFORMAT_UBYTE4N;
	desc->layout.attrs[ATTR_rounded_rect_border_color].format = SG_VERTEXFORMAT_UBYTE4N;
}

static const struct material_hook rounded_rect_hooks[] = {
	{ "shader", { .shader = rounded_rect_shader_desc } },
	{ "pipeline", { .pipeline = pipeline_rounded_rect } },
	{ "submit", { .submit = submit_rounded_rect } },
	{ NULL, { NULL } },
};

static int
lset_material_id(lua_State *L) {
	int id = luaL_checkinteger(L, 1);
	if (id <= 0) {
		return luaL_error(L, "Invalid rounded rect material id %d", id);
	}
	material_id = id;
	return 0;
}

static uint32_t
check_pixel_field(lua_State *L, const char *name, int mandatory, uint32_t fallback) {
	uint32_t value;
	if (lua_getfield(L, 1, name) == LUA_TNIL) {
		lua_pop(L, 1);
		if (mandatory) {
			luaL_error(L, "Missing rounded rect field: %s", name);
			return 0;
		}
		return fallback;
	}
	lua_Number n = luaL_checknumber(L, -1);
	lua_pop(L, 1);
	if (n < 0.0 || n > 65535.0) {
		luaL_error(L, "Invalid rounded rect field .%s = %f", name, (double)n);
		return 0;
	}
	value = (uint32_t)n;
	return value;
}

static uint32_t
check_color_field(lua_State *L, const char *name, uint32_t fallback) {
	uint32_t value = fallback;
	if (lua_getfield(L, 1, name) == LUA_TNUMBER) {
		value = (uint32_t)lua_tointeger(L, -1);
	}
	lua_pop(L, 1);
	return value;
}

static int
lrounded_rect(lua_State *L) {
	if (material_id <= 0) {
		return luaL_error(L, "Rounded rect material is not registered");
	}
	luaL_checktype(L, 1, LUA_TTABLE);
	struct rounded_payload payload;
	uint32_t width = check_pixel_field(L, "width", 1, 0);
	uint32_t height = check_pixel_field(L, "height", 1, 0);
	uint32_t radius = check_pixel_field(L, "radius", 0, 0);
	uint32_t border_width = check_pixel_field(L, "border_width", 0, 0);
	uint32_t fill = check_color_field(L, "fill", 0xffffffffu);
	if (width == 0 || height == 0) {
		return luaL_error(L, "Invalid rounded rect size %dx%d", width, height);
	}
	payload.size = (width << 16) | height;
	payload.shape = (radius << 16) | border_width;
	payload.fill = fill;
	struct material_push_item item = {
		.sprite = -1,
		.data = &payload,
	};
	return material_push(L, material_id, &item);
}

int
luaopen_playground_material_rounded_rect(lua_State *L) {
	luaL_checkversion(L);
	luaL_Reg l[] = {
		{ "set_material_id", lset_material_id },
		{ "rect", lrounded_rect },
		{ "instance_size", NULL },
		{ "hooks", NULL },
		{ NULL, NULL },
	};
	luaL_newlib(L, l);
	lua_pushinteger(L, sizeof(struct rounded_inst));
	lua_setfield(L, -2, "instance_size");
	material_push_hooks(L, rounded_rect_hooks);
	lua_setfield(L, -2, "hooks");
	return 1;
}
