local render = require "soluna.render"
local matext = require "soluna.material.ext"
local resolve = require "playground.material.svg_resolve"

local ctx = ...
resolve.set_material_id(ctx.id)

local inst_buffer = render.buffer {
	type = "vertex",
	label = "playground-svg-resolve-instance",
	size = resolve.instance_size * ctx.settings.draw_instance,
}
local bindings = render.bindings()
bindings:vbuffer(0, inst_buffer)
bindings:sampler(0, ctx.default_sampler)

return {
	name = "svg_resolve",
	cobj = matext.new {
		id = ctx.id,
		instance_size = resolve.instance_size,
		inst_buffer = inst_buffer,
		transient_buffer = ctx.transient_buffer,
		bindings = bindings,
		uniform_slot = 0,
		sr_buffer = ctx.sr_buffer,
		sprite_bank = ctx.bank_ptr,
		texture_view_slot = 1,
		hooks = resolve.hooks,
		label = "playground-svg-resolve-pipeline",
	},
}
