local render = require "soluna.render"
local matext = require "soluna.material.ext"
local rounded_rect = require "playground.material.rounded_rect"

local ctx = ...

rounded_rect.set_material_id(ctx.id)

local inst_buffer = render.buffer {
	type = "vertex",
	label = "playground-rounded-rect-instance",
	size = rounded_rect.instance_size * ctx.settings.draw_instance,
}

local bindings = render.bindings()
bindings:vbuffer(0, inst_buffer)

return {
	name = "rounded_rect",
	cobj = matext.new {
		id = ctx.id,
		instance_size = rounded_rect.instance_size,
		inst_buffer = inst_buffer,
		transient_buffer = ctx.transient_buffer,
		bindings = bindings,
		uniform_slot = 0,
		sr_buffer = ctx.sr_buffer,
		hooks = rounded_rect.hooks,
		label = "playground-rounded-rect-pipeline",
	},
}
